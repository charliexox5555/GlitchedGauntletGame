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
local function firstWinCoins(result: Progress.Result): number
	local n = Economy.MATCH_BONUS.firstWin
	if not result.counts then
		n *= Economy.MATCH_COINS.botScale
	end
	return math.floor(n)
end

-- Does a match now move the season pass?
local function seasonCounts(now: number): boolean
	return SeasonPass.open(now, game:GetService("RunService"):IsStudio())
end

-- Never yields the caller: the write runs on its own thread.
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
	local stats = TaskPath.cleanMatch(taskStats)
	local gunMatch = if result.left then nil else GunLevels.cleanMatch(gunStats)
	task.spawn(function()
		pending += 1
		local txId = string.sub(`m:{matchKey}:{userId}`, 1, 64)
		local gain: Progress.Gain? = nil
		local paid = 0
		local taskPay: TaskPath.Payout? = nil
		local seasonTiers = 0
		local seasonTierNow = 0 -- the tier after this match (telemetry)
		local firstWin = 0
		local gunGains: { GunLevels.Gain } = {}
		local levelPaid = LevelRewards.empty()
		local gunPaid: { [string]: LevelRewards.Paid } = {}
		local packGift = false
		local ok, why = false, nil :: string?
		for attempt = 0, #RETRY_AFTER do
			if attempt > 0 then
				-- closing: the long backoff would outlast BindToClose and drop the report
				local t = os.clock()
				while os.clock() - t < (if closing then SHUTDOWN_RETRY else RETRY_AFTER[attempt]) do
					task.wait(0.5)
				end
			end
			ok, why = PlayerDataService.transactUserId(userId, txId, function(data: PlayerData.Data)
				taskPay = nil
				seasonTiers = 0
				gunGains = {}
				levelPaid = LevelRewards.empty()
				gunPaid = {}
				packGift = false
				if gunMatch then
					gunGains =
						GunLevels.applyMatch(data.gunxp, gunMatch, result.won, not result.counts)
				end
				local now = os.time()
				local matchesBefore = data.prog.matches
				local levelGain = Progress.apply(data.prog, result, now)
				gain = levelGain
				if
					not result.left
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
						SeasonPass.applyMatch(data.season, {
							liveSeconds = result.liveSeconds or 0,
							roundsWon = result.roundsWon,
							won = result.won,
							left = result.left,
							botsOnly = not result.counts,
						}, today), data.season.tier
				end
				if data.earn.day ~= today then
					data.earn = { day = today, coins = 0 }
				end
				local room = math.max(Economy.MATCH_COINS.dailyCap - data.earn.coins, 0)
				paid = math.min(
					matchCoins(result, matchesBefore),
					room,
					Inventory.MAX_COINS - data.coins
				)
				data.coins += paid
				data.earn.coins += paid
				firstWin = 0
				if result.won and not result.left and data.earn.win ~= true then
					firstWin = math.min(firstWinCoins(result), Inventory.MAX_COINS - data.coins)
					data.earn.win = true
					data.coins += firstWin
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
			end, "Match")
			if ok or (why ~= "saving" and why ~= "busy") then
				break
			end
		end
		pending -= 1
		if not ok then
			warn(`[Progression] match {matchKey} for {userId} not saved: {why}`)
			return
		end
		local player = game:GetService("Players"):GetPlayerByUserId(userId)
		local g = gain
		if player and g then
			local label = if type(mode) == "string" then mode else "Duel"
			if
				g.levelFrom < Onboarding.BEGINNER_MAX_LEVEL
				and g.levelTo >= Onboarding.BEGINNER_MAX_LEVEL
			then
				Telemetry.event(player, "Beginner graduated", 1)
			end
			Telemetry.levelReward(player, "Player", levelPaid)
			if stats and stats.glitchWin and not result.left then
				BadgeAwardService.award(player, "Glitched")
			end
			for _, p in gunPaid do
				Telemetry.levelReward(player, "Gun", p)
			end
			if seasonTiers > 0 then
				Telemetry.seasonTier(player, seasonTierNow)
			end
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
			progressEvent:FireClient(player, {
				kind = "gain",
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
			})
			TaskService.notify(player, taskPay)
		end
	end)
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
