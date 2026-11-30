--!strict
-- The task Path on the server (vault/01 Design/Tasks and Rewards.md; list in Config/Tasks, rules in
-- Shared/TaskPath). No remote in: every count comes from server decisions.
--   * Matches: ProgressionService applies a match's task stats in the same PlayerData write as its XP and match
--     pay (txId "m:<matchKey>:<userId>"), with TaskService.pay, then calls TaskService.notify.
--   * Range (lobby only): Range/RangeEvents counts are held here and written in one PlayerData change, at once
--     when they finish a task, else RANGE_FLUSH seconds after the first, and when the player leaves.
-- Out: TaskEvent (server -> one client) with what finished, for the toast. The Path is published by
-- Shared/PlayerData as the "Tasks" StringValue.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Inventory = require(ReplicatedStorage.Shared.Config.Inventory)
local LobbyNet = require(ReplicatedStorage.Lobby.LobbyNet)
local PlayerData = require(ReplicatedStorage.Shared.PlayerData)
local TaskPath = require(ReplicatedStorage.Shared.TaskPath)
local Tasks = require(ReplicatedStorage.Shared.Config.Tasks)
local PlayerDataService = require(script.Parent.PlayerDataService)
local Telemetry = require(script.Parent.Parent.Telemetry)

local TaskService = {}

type Pending = { stats: TaskPath.RangeStats, timer: thread?, tries: number }

local MAX_TRIES = 3 -- a range write that failed (DataStore busy) is tried again this many times

local pending: { [Player]: Pending } = {}
local flushing: { [Player]: boolean } = {}
local inFlightStats: { [Player]: TaskPath.RangeStats } = {}
local inFlight = 0

-- Inside a PlayerData change (no yields): pays what a Path change earned. Balances stop at their caps.
function TaskService.pay(data: PlayerData.Data, payout: TaskPath.Payout)
	data.coins = math.min(data.coins + payout.coins, Inventory.MAX_COINS)
	data.tickets = math.min(data.tickets + payout.tickets, Economy.MAX_TICKETS)
	if payout.title then
		PlayerData.grantTitle(data, payout.title)
	end
end

-- After the write landed: the toast, and analytics for each finished set.
function TaskService.notify(player: Player?, payout: TaskPath.Payout?)
	if not player or not payout or #payout.done == 0 then
		return
	end
	for _, setId in payout.sets do
		Telemetry.event(player, "Task set done", 1, setId)
	end
	LobbyNet.event("TaskEvent"):FireClient(player, {
		done = payout.done,
		coins = payout.coins,
		tickets = payout.tickets,
		parts = payout.parts,
		sets = payout.sets,
		title = payout.title,
	})
end

local function mergeStats(a: TaskPath.RangeStats?, b: TaskPath.RangeStats?): TaskPath.RangeStats
	local sa = a or { visit = 0, targets = 0, bots = 0, botSlots = { Primary = 0, Secondary = 0 } }
	local sb = b or { visit = 0, targets = 0, bots = 0, botSlots = { Primary = 0, Secondary = 0 } }
	return {
		visit = math.max(sa.visit, sb.visit),
		targets = math.min(sa.targets + sb.targets, 1000),
		bots = math.min(sa.bots + sb.bots, 1000),
		botSlots = {
			Primary = math.min(sa.botSlots.Primary + sb.botSlots.Primary, 1000),
			Secondary = math.min(sa.botSlots.Secondary + sb.botSlots.Secondary, 1000),
		},
	}
end

-- Pushes pending/in-flight Range counts straight onto the client's replicated Tasks value
-- so the HUD updates on the exact frame each target or bot registers (before the DataStore flush lands).
local function publishPreview(player: Player)
	if player.Parent ~= Players then
		return
	end
	local data = PlayerDataService.get(player)
	if not data or not TaskPath.open(data.prog.matches) then
		return
	end
	local preview = TaskPath.clean(data.tasks)
	local p = pending[player]
	local combined = mergeStats(inFlightStats[player], if p then p.stats else nil)
	if combined.visit > 0 or combined.targets > 0 or combined.bots > 0 then
		TaskPath.applyRange(preview, combined, data.prog.level)
	end
	local value = player:FindFirstChild(PlayerData.TASKS)
	if value and value:IsA("StringValue") then
		value.Value = HttpService:JSONEncode(preview)
	end
end

local function flush(player: Player)
	local p = pending[player]
	if not p then
		return
	end
	if flushing[player] then
		p.timer = nil -- the write in flight sends these after it
		return
	end
	pending[player] = nil
	if p.timer and coroutine.running() ~= p.timer then
		pcall(task.cancel, p.timer)
	end
	flushing[player] = true
	inFlight += 1
	local stats = p.stats
	inFlightStats[player] = stats
	local payout: TaskPath.Payout? = nil
	-- by UserId: a player who just left is still written (the record may already be gone)
	local ok, why = PlayerDataService.transactUserId(
		player.UserId,
		PlayerDataService.newTxId(),
		function(data: PlayerData.Data)
			payout = nil
			if not TaskPath.open(data.prog.matches) then
				return false, "closed"
			end
			local result = TaskPath.applyRange(data.tasks, stats, data.prog.level)
			TaskService.pay(data, result)
			payout = result
			return true
		end,
		"Task"
	)
	inFlight -= 1
	flushing[player] = nil
	inFlightStats[player] = nil
	if ok then
		if player.Parent == Players then
			TaskService.notify(player, payout)
			if pending[player] then
				publishPreview(player)
			end
		end
	elseif why ~= "closed" then
		if
			(why == "saving" or why == "busy")
			and player.Parent == Players
			and p.tries < MAX_TRIES
		then
			-- put the counts back (with any that arrived meanwhile) and try again later
			local back = pending[player]
			if back then
				back.stats.visit = math.max(back.stats.visit, stats.visit)
				back.stats.targets = math.min(back.stats.targets + stats.targets, 1000)
				back.stats.bots = math.min(back.stats.bots + stats.bots, 1000)
				local from, to = stats.botSlots, back.stats.botSlots
				to.Primary = math.min(to.Primary + from.Primary, 1000)
				to.Secondary = math.min(to.Secondary + from.Secondary, 1000)
				back.tries = math.max(back.tries, p.tries + 1)
			else
				pending[player] = { stats = stats, tries = p.tries + 1 }
			end
			publishPreview(player)
			local again = pending[player]
			if again and not again.timer then
				again.timer = task.delay(Tasks.RANGE_FLUSH, flush, player)
			end
			return
		end
		warn(`[TaskService] range progress for {player.UserId} not saved: {why}`)
	end
	-- counts that arrived during the write go out next
	local later = pending[player]
	if later and not later.timer then
		task.spawn(flush, player)
	end
end

local function onRange(player: Player, kind: string, slot: string?)
	local data = PlayerDataService.get(player)
	if not data or not TaskPath.open(data.prog.matches) or not TaskPath.wantsRange(data.tasks) then
		return
	end
	local p = pending[player]
	if not p then
		p = {
			stats = { visit = 0, targets = 0, bots = 0, botSlots = { Primary = 0, Secondary = 0 } },
			tries = 0,
		}
		pending[player] = p
	end
	local s = p.stats
	if kind == "visit" then
		s.visit = 1
	elseif kind == "target" then
		s.targets = math.min(s.targets + 1, 1000)
	elseif kind == "bot" then
		s.bots = math.min(s.bots + 1, 1000)
		if slot == "Primary" or slot == "Secondary" then
			s.botSlots[slot] = math.min(s.botSlots[slot] + 1, 1000)
		end
	else
		return
	end
	publishPreview(player)
	if TaskPath.rangeFinishes(data.tasks, s) then
		task.spawn(flush, player) -- the reward lands now
	elseif not p.timer then
		p.timer = task.delay(Tasks.RANGE_FLUSH, flush, player)
	end
end

function TaskService.init() end

function TaskService.start()
	local RangeEvents = require(script.Parent.Parent.Range.RangeEvents)
	RangeEvents.connect(onRange)
	Players.PlayerRemoving:Connect(function(player: Player)
		local p = pending[player]
		if p then
			if p.timer then
				pcall(task.cancel, p.timer)
				p.timer = nil
			end
			task.spawn(flush, player)
		end
	end)
	game:BindToClose(function()
		for player in pending do
			task.spawn(flush, player)
		end
		local t = os.clock()
		while (inFlight > 0 or next(pending) ~= nil) and os.clock() - t < 20 do
			task.wait(0.2)
		end
	end)
end

return TaskService
