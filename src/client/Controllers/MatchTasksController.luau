--!strict
-- The task Path panel in a match (vault/01 Design/Tasks and Rewards.md). A copy of the lobby's Studio-built
-- LobbyTasks screen, named MatchTasks, drawn by Shared/TaskPanelView:
--   * never in a fight (owner 2026-11-29: it came back on every kill, "showing up too much");
--   * at the round's end, when a task moved in that round, with a chime if one was finished;
--   * once before round 1's fight (the 3-2-1), as a reminder of what's open;
--   * never over the draft screen or the win screen;
--   * HIDE SIDE TASKS / HIDE HUD always hide it (Config/SettingsApply SIDE_TASK_GUIS lists "MatchTasks", and
--     Shared/SettingsApply owns its Enabled);
--   * only with the Path open and a part left (the lobby's own panel stays hidden while armed).
-- The counts are the server's live preview (StatsService); the save itself is written at the match end.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LessonConfig = require(ReplicatedStorage.Shared.Config.Lesson)
local MatchState = require(ReplicatedStorage.Shared.MatchState)
local PlayZone = require(ReplicatedStorage.Shared.PlayZone)
local StateValues = require(ReplicatedStorage.Shared.StateValues)
local TaskPanelView = require(ReplicatedStorage.Shared.TaskPanelView)
local TaskPath = require(ReplicatedStorage.Shared.TaskPath)
local UiLayout = require(ReplicatedStorage.Shared.UiLayout)
local UiRoot = require(ReplicatedStorage.Shared.UiRoot)
local UiSfx = require(ReplicatedStorage.Shared.UiSfx)
local DraftController = require(script.Parent.DraftController)

local MatchTasksController = {}

local player = Players.LocalPlayer
local GUI_NAME = "MatchTasks"
local CHECK_EVERY = 0.25 -- s: the draft screen opens and closes on its own, so it is polled

local view: TaskPanelView.View? = nil
local moved = false -- a task moved since the panel last showed
local finished = false -- ...and one was finished
local lastPartKey = ""
local lastProgress: { [string]: number } = {}
local seeded = false

local function wanted(): boolean
	if PlayZone.get(player) ~= "Match" or DraftController.isOpen() then
		return false
	end
	local phase = MatchState.phase()
	if MatchState.get("Mode") == LessonConfig.MODE then
		return false -- practice counts for no task
	end
	return (phase == "RoundEnd" and moved and MatchState.get("MatchWinner") == nil)
		or (phase == "Countdown" and MatchState.get("Round") == 1)
end

local function checkProgressChange()
	local s = TaskPanelView.state(player)
	local _, part = TaskPath.current(s)
	local partKey = `{s.set}:{s.part}`
	local rawLevel = StateValues.get(player, "Level")
	local level = if typeof(rawLevel) == "number" then rawLevel else 1
	if not seeded or PlayZone.get(player) ~= "Match" then
		lastPartKey = partKey
		table.clear(lastProgress)
		if part then
			for _, task in part.tasks do
				lastProgress[task.id] = TaskPath.progress(s, task, level)
			end
		end
		seeded = true
		return
	end

	local progressed = false
	local completed = false
	if partKey ~= lastPartKey then
		progressed = true
		completed = true
	elseif part then
		for _, task in part.tasks do
			local cur = TaskPath.progress(s, task, level)
			local prev = lastProgress[task.id] or 0
			if cur > prev then
				progressed = true
				if prev < task.target and cur >= task.target then
					completed = true
				end
			end
		end
	end

	lastPartKey = partKey
	table.clear(lastProgress)
	if part then
		for _, task in part.tasks do
			lastProgress[task.id] = TaskPath.progress(s, task, level)
		end
	end

	moved = moved or progressed
	finished = finished or completed
end

local function render()
	local v = view
	if v then
		TaskPanelView.render(v, player, wanted())
	end
end

function MatchTasksController.init() end

function MatchTasksController.start()
	task.spawn(function()
		local ok, source = pcall(UiRoot.source, "Lobby", "LobbyTasks")
		if not ok or not source then
			warn("[MatchTasks] the LobbyTasks template is missing")
			return
		end
		local playerGui = player:WaitForChild("PlayerGui")
		local old = playerGui:FindFirstChild(GUI_NAME)
		if old then
			old:Destroy()
		end
		local gui = source:Clone()
		gui.Name = GUI_NAME
		gui.ResetOnSpawn = false
		gui.Enabled = true -- the panel inside shows itself; SettingsApply turns the screen off for HIDE SIDE TASKS
		UiRoot.applyLayer(gui)
		local v = TaskPanelView.bind(gui)
		if not v then
			gui:Destroy()
			warn(
				"[MatchTasks] LobbyTasks panel or its Row template is missing (tools/studio/BuildTaskRow.luau)"
			)
			return
		end
		v.panel.Visible = false
		gui.Parent = playerGui
		UiLayout.watch(gui) -- the same per-device Fit scale as the lobby panel
		view = v
		TaskPanelView.watch(player, function()
			checkProgressChange()
			render()
		end)
		MatchState.changed("Phase"):Connect(function()
			if MatchState.phase() == "RoundEnd" then
				if finished then
					UiSfx.play("RewardCollect")
				end
			elseif MatchState.phase() == "Draft" then
				moved, finished = false, false -- shown at the round's end: from here on it counts the next round
			end
			render()
		end)
		PlayZone.onLocalChanged(function()
			moved, finished, seeded = false, false, false
			render()
		end)
		render()
		local shown = false
		while gui.Parent do
			task.wait(CHECK_EVERY)
			local now = wanted()
			if now ~= shown then
				shown = now
				render()
			end
		end
	end)
end

return MatchTasksController
