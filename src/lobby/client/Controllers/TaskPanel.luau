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
local Router = require(script.Parent.Parent.Util.Router)

local TaskPanel = {}

local player = Players.LocalPlayer

local view: TaskPanelView.View? = nil

local function render()
	local v = view
	if v then
		local zone = PlayZone.get(player)
		local canRange = zone == "Lobby" and (Release.RANGE_OPEN or RunService:IsStudio())
		TaskPanelView.render(v, player, zone ~= "Match" and Router.current() == nil, canRange)
	end
end

-- One row per finished task (a match's wait for its results screen: RewardToast is paused in a fight), then the bonus
-- and what else came. The coins themselves never get a row of their own (Config/RewardSources Task is silent).
local function toasts(p: LobbyNet.TaskEventPayload)
	local function coins(amount: number, from: string)
		if amount > 0 then
			RewardToast.push({
				text = "Coins",
				amount = amount,
				from = from,
				icon = ShopCatalog.ART.coin,
				accent = UiStyle.COLOR.primary,
				sound = "RewardCollect",
			})
		end
	end
	local taskCoins = 0
	for _, d in p.done do
		taskCoins += d.coins
		coins(d.coins, d.text)
	end
	coins(
		math.max(0, p.coins - taskCoins),
		if p.sets[1] then `{p.sets[1]} tasks complete` else "Task bonus"
	)
	if p.tickets > 0 then
		RewardToast.push({
			text = if p.tickets == 1 then "Ticket" else "Tickets",
			amount = p.tickets,
			from = if p.sets[1] then `{p.sets[1]} tasks complete` else "Task bonus",
			icon = ShopCatalog.ART.ticket,
			accent = UiStyle.COLOR.primary,
			sound = "RewardRare",
		})
	end
	if p.title then
		RewardToast.push({
			text = `{p.title} title`,
			from = "Tasks complete",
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
