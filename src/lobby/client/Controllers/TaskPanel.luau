--!strict
-- The task Path panel in the lobby (vault/01 Design/Tasks and Rewards.md): the showing part's tasks in the
-- top-left LobbyTasks panel, drawn by Shared/TaskPanelView. Read only: the server owns the Path (LobbyServer
-- Services/TaskService).
--   * Shows once the Path is open, in the lobby and the Range, with no menu open; hidden when the Path is done.
--     HIDE SIDE TASKS / HIDE HUD always hide it (Shared/SettingsApply owns the ScreenGui's Enabled). In a match
--     Controllers/MatchTasksController shows its own copy before each round.
--   * TaskEvent: a toast per finished task, then one for a finished set / Ticket / title.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local LobbyNet = require(ReplicatedStorage.Lobby.LobbyNet)
local PlayZone = require(ReplicatedStorage.Shared.PlayZone)
local Release = require(ReplicatedStorage.Shared.Config.Release)
local RewardToast = require(ReplicatedStorage.Shared.RewardToast)
local ShopCatalog = require(ReplicatedStorage.Lobby.ShopCatalog)
local TaskPanelView = require(ReplicatedStorage.Shared.TaskPanelView)
local UiSfx = require(ReplicatedStorage.Shared.UiSfx)
local UiStyle = require(ReplicatedStorage.Shared.Config.UiStyle)
local RewardToastController = require(script.Parent.RewardToastController)
local Router = require(script.Parent.Parent.Util.Router)

local TaskPanel = {}

local player = Players.LocalPlayer

local view: TaskPanelView.View? = nil

local function commas(n: number): string
	local s = tostring(math.max(0, math.floor(n)))
	while true do
		local nextStr, k = string.gsub(s, "^(%d+)(%d%d%d)", "%1,%2")
		s = nextStr
		if k == 0 then
			break
		end
	end
	return s
end

local function render()
	local v = view
	if v then
		local zone = PlayZone.get(player)
		local canRange = zone == "Lobby" and (Release.RANGE_OPEN or RunService:IsStudio())
		TaskPanelView.render(v, player, zone ~= "Match" and Router.current() == nil, canRange)
	end
end

local function toasts(p: LobbyNet.TaskEventPayload)
	if PlayZone.get(player) == "Match" then
		return -- the match HUD has the screen; the panel shows the new progress before the next round
	end
	RewardToastController.suppress(p.coins, p.tickets, p.title)
	local taskCoins = 0
	for _, d in p.done do
		taskCoins += d.coins
		RewardToast.push({
			title = "Task Complete",
			subtitle = d.text,
			leftIcon = ShopCatalog.ART.coinStack,
			icon = ShopCatalog.ART.coin,
			badge = "+" .. commas(d.coins),
			accent = UiStyle.COLOR.primary,
			sound = "RewardCollect",
		})
	end
	local bonusCoins = math.max(0, p.coins - taskCoins)
	for _, id in p.sets do
		local useBonus = bonusCoins > 0
		RewardToast.push({
			title = `{id} Set Complete`,
			subtitle = if useBonus
				then `Set clear bonus (+{commas(bonusCoins)} Coins)!`
				else "All tasks in this set cleared!",
			leftIcon = ShopCatalog.ART.coinStack,
			icon = if useBonus then ShopCatalog.ART.coin else nil,
			badge = if useBonus then "+" .. commas(bonusCoins) else "DONE",
			accent = UiStyle.COLOR.primary,
			sound = "RewardRare",
		})
		if useBonus then
			bonusCoins = 0
		end
	end
	if bonusCoins > 0 then
		RewardToast.push({
			title = "Part Complete",
			subtitle = "All tasks cleared bonus!",
			leftIcon = ShopCatalog.ART.coinStack,
			icon = ShopCatalog.ART.coin,
			badge = "+" .. commas(bonusCoins),
			accent = UiStyle.COLOR.primary,
			sound = "RewardCollect",
		})
	end
	if p.tickets > 0 then
		local word = if p.tickets == 1 then "Ticket" else "Tickets"
		RewardToast.push({
			title = word .. " Earned",
			subtitle = "Task set completion reward!",
			icon = ShopCatalog.ART.ticket,
			badge = `×{p.tickets}`,
			accent = UiStyle.COLOR.primary,
			sound = "RewardRare",
		})
	end
	if p.title then
		RewardToast.push({
			title = "Title Unlocked",
			subtitle = `Unlocked the {p.title} title!`,
			badge = "NEW",
			accent = UiStyle.COLOR.primary,
			sound = "RewardRare",
		})
	end
end

function TaskPanel.init() end

function TaskPanel.start()
	task.spawn(function()
		local gui = player:WaitForChild("PlayerGui"):WaitForChild("LobbyTasks", 30)
		view = gui and TaskPanelView.bind(gui)
		if not view then
			warn(
				"[TaskPanel] LobbyTasks panel or its Row template is missing (tools/studio/BuildTaskRow.luau)"
			)
			return
		end
		TaskPanelView.attachRangeButton(view :: TaskPanelView.View, function()
			if
				PlayZone.get(player) == "Lobby" and (Release.RANGE_OPEN or RunService:IsStudio())
			then
				UiSfx.play("Click")
				LobbyNet.event("RangeTravel"):FireServer()
			end
		end)
		TaskPanelView.watch(player, render)
		PlayZone.onLocalChanged(function()
			render()
		end)
		Router.onChanged(function()
			render()
		end)
		render()
	end)
	LobbyNet.event("TaskEvent").OnClientEvent:Connect(toasts)
end

return TaskPanel
