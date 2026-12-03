--!strict
-- Match notifications (vault/02 Art/UI Notifications.md): one small toast
-- under the top bar instead of the old full-width banner. Round start (GET
-- READY with the round and gun tier, no big 3-2-1: the top bar's clock counts
-- it), FIGHT, MATCH POINT, SUDDEN DEATH, ROUND WON / LOST / DRAW, VICTORY /
-- DEFEAT, waiting and locked-in. The toast is built in Studio
-- (StarterGui.Notify, backup tools/studio/BuildNotify.luau); this only decides
-- what it says. A long band that fades out at both ends (no box, strip,
-- glow or pills; owner 2026-11-14). It shows what MatchState says; the server decides all of it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StateValues = require(ReplicatedStorage.Shared.StateValues)
local UiWait = require(ReplicatedStorage.Shared.Util.UiWait)
local need = UiWait.child
local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config.Match)
local MatchState = require(ReplicatedStorage.Shared.MatchState)
local LessonConfig = require(ReplicatedStorage.Shared.Config.Lesson)
local Teams = require(ReplicatedStorage.Shared.Mods.Teams)
local TestMode = require(ReplicatedStorage.Shared.TestMode)
local UiStyle = require(ReplicatedStorage.Shared.Config.UiStyle) -- FLAGS only (Roblox UI placement)

local ArenaConfig = require(ReplicatedStorage.Shared.Config.Arena)
local ArenaState = require(script.Parent.Parent.Util.ArenaState)
local UiSound = require(script.Parent.Parent.Util.UiSound)
local WaitGui = require(script.Parent.Parent.Util.WaitGui)

local MatchHudController = {}

local player = Players.LocalPlayer

local TICK = 0.1 -- seconds between refreshes
local FIGHT_MESSAGE_TIME = 1.2 -- seconds "FIGHT" stays up
local SUDDEN_DEATH_MESSAGE_TIME = 2.5 -- seconds "SUDDEN DEATH" stays up
local RESET_TRIES = 10

export type Tone = "neutral" | "ally" | "enemy" | "gold" | "danger"
local TONE: { [Tone]: Color3 } = {
	neutral = Color3.fromHex("F4F6F9"),
	ally = Color3.fromHex("3FE0F2"),
	enemy = Color3.fromHex("FF5A4E"),
	gold = Color3.fromHex("FFC83D"),
	danger = Color3.fromHex("FF4D5E"),
}
local WHITE = Color3.new(1, 1, 1)

-- The sound a notification makes as it comes in (by its title).
local SOUND: { [string]: string } = {
	["SUDDEN DEATH"] = "Banner",
	["GUNS UP"] = "Banner",
	["MATCH POINT"] = "Banner",
	FIGHT = "Fight",
	["ROUND WON"] = "RoundWon",
	["CLUTCH!"] = "RoundWon",
	["ACE!"] = "RoundWon",
	["FLAWLESS!"] = "RoundWon",
	["ROUND LOST"] = "RoundLost",
	DRAW = "Banner",
	-- VICTORY / DEFEAT: silent here. The ending song (MatchEnd) is started by
	-- the win cutscene (Util/WinCutscene), which runs on its clock.
}

type Ui = {
	gui: ScreenGui,
	fit: UIScale,
	band: CanvasGroup,
	title: TextLabel,
	titleShadow: TextLabel,
	sub: TextLabel,
	full: UDim2, -- the band's open size (Scale)
	root: Frame,
	home: UDim2, -- the band's own spot in the root
	shown: string,
	token: number,
}

local function tween(
	inst: Instance,
	time: number,
	goal: { [string]: any },
	style: Enum.EasingStyle?,
	dir: Enum.EasingDirection?
)
	TweenService:Create(
		inst,
		TweenInfo.new(time, style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out),
		goal
	):Play()
end

local function myTeam(): number
	return Teams.of(player) or 1
end

-- The round's weapon phase (MatchState.phaseFor: the full loadout, every round).
local function tierFor(round: number): Config.Phase
	return MatchState.phaseFor(round)
end

local function bind(): Ui
	local gui = WaitGui("Notify") :: ScreenGui
	local root = need(gui, "Root") :: Frame
	local band = need(root, "Band") :: CanvasGroup
	local ui: Ui = {
		gui = gui,
		fit = need(root, "Fit") :: UIScale,
		band = band,
		title = need(band, "Title") :: TextLabel,
		titleShadow = need(band, "Shadow") :: TextLabel,
		sub = need(band, "Sub") :: TextLabel,
		full = band.Size,
		root = root,
		home = band.Position,
		shown = "",
		token = 0,
	}
	band.Visible = false
	band.GroupTransparency = 1

	-- The band is Scale (tools/studio/modules/UiToScale); each device's size
	-- and place come from Shared/UiLayout.
	return ui
end

-- Show (or update) the band; an empty title hides it.
local function show(ui: Ui, kicker: string, title: string, sub: string, tone: Tone)
	ui.sub.Text = if kicker ~= "" and sub ~= ""
		then kicker .. "  ·  " .. sub
		elseif kicker ~= "" then kicker
		else sub
	if title == ui.shown then
		return
	end
	local was = ui.shown
	ui.shown = title
	ui.token += 1
	local token = ui.token
	-- Open / close from the middle in Scale (the screen is Scale now).
	local full = ui.full
	local function across(k: number): UDim2
		return UDim2.new(full.X.Scale * k, full.X.Offset * k, full.Y.Scale, full.Y.Offset)
	end
	if title == "" then
		-- Out: the band closes toward its middle and fades.
		tween(
			ui.band,
			0.22,
			{ Size = across(0.6), GroupTransparency = 1 },
			Enum.EasingStyle.Quad,
			Enum.EasingDirection.In
		)
		task.delay(0.24, function()
			if token == ui.token then
				ui.band.Visible = false
			end
		end)
		return
	end
	ui.title.Text = title
	ui.titleShadow.Text = title
	ui.title.TextColor3 = if tone == "neutral" then WHITE else TONE[tone]
	if was == "" then
		-- In: the band opens from its middle and fades in.
		ui.band.Visible = true
		ui.band.Size = across(0.4)
		ui.band.GroupTransparency = 1
		tween(ui.band, 0.32, { Size = full, GroupTransparency = 0 })
	else
		-- A new message in the open band: the words dip and come back.
		ui.band.GroupTransparency = 0.5
		tween(ui.band, 0.2, { GroupTransparency = 0 })
	end
	local sound = SOUND[title]
	if sound then
		UiSound.play(sound)
	end
end

local liveSince = -math.huge
local suddenSince = -math.huge
-- A short fight-time alert (MatchHudController.alert), e.g. OUTSIDE THE ZONE.
local alertTitle, alertSub, alertTone, alertUntil = "", "", "danger" :: Tone, -math.huge

-- The practice lane's cue (Controllers/LessonController): while set, the band shows only this ("" hides it).
local lessonTitle: string? = nil
local LESSON_TOP = 22 -- px from the top of the screen (the pips are in the 10 above)
local lessonSub, lessonTone = "", "neutral" :: Tone
function MatchHudController.setLesson(title: string?, sub: string, tone: string)
	lessonTitle, lessonSub = title, sub
	lessonTone = (if TONE[tone :: any] then tone else "neutral") :: any
end

-- A cue is on the band now (the arena's hint under its clock steps aside).
function MatchHudController.cueUp(): boolean
	return lessonTitle ~= nil and lessonTitle ~= ""
end

-- The practice lane has no score bar, so its band goes right to the top, under the step pips (owner 2026-11-29: "too
-- low on the screen"), beside Roblox's buttons and off the fight.
local function place(ui: Ui, lesson: boolean)
	local at = ui.home
	if lesson then
		local up = ui.gui.AbsolutePosition.Y + LESSON_TOP - ui.root.AbsolutePosition.Y
		at = UDim2.new(
			at.X,
			UDim.new(at.Y.Scale, at.Y.Offset + math.round(up / math.max(ui.fit.Scale, 0.01)))
		)
	end
	if ui.band.Position ~= at then
		ui.band.Position = at
	end
end

local function refresh(ui: Ui)
	local cue = lessonTitle
	-- only the practice lane has no score bar up there (a duel's and the arena's bar are)
	place(ui, cue ~= nil and not ArenaState.on() and MatchState.get("Mode") == LessonConfig.MODE)
	if cue then
		show(ui, "", cue, lessonSub, lessonTone)
		return
	end
	local phase = MatchState.phase()
	local mine = myTeam()
	local scoreOne = MatchState.get("Score1") or 0
	local scoreTwo = MatchState.get("Score2") or 0
	local round = MatchState.get("Round") or 0
	local now = os.clock()
	local myScore = if mine == 1 then scoreOne else scoreTwo
	local theirScore = if mine == 1 then scoreTwo else scoreOne
	local scoreLine = string.format(
		'<font color="#%s">%d</font>  —  <font color="#%s">%d</font>',
		TONE.ally:ToHex(),
		myScore,
		TONE.enemy:ToHex(),
		theirScore
	)
	local tier = tierFor(round)
	local roundTag = string.format("ROUND %d · %s", round, string.upper(tier.name))
	local roundsGoal = MatchState.roundsToWin()
	local pointScore = roundsGoal - 1
	local matchPoint = myScore == pointScore or theirScore == pointScore

	local kicker, title, sub, tone = "", "", "", "neutral" :: Tone
	if phase == "Vote" then
		-- the map vote screen (MapVoteController) has the middle: no banner
		title = ""
	elseif phase == "Waiting" then
		title, sub = "WAITING FOR OPPONENT", string.format("First to %d", roundsGoal)
	elseif phase == "Draft" then
		-- The draft screen covers the middle until you've locked in.
		if StateValues.get(player, "DraftLocked") == true then
			kicker, title, sub, tone = roundTag, "LOCKED IN", "Waiting for the others", "ally"
		end
	elseif phase == "Countdown" then
		kicker = string.format("ROUND %d", round)
		if matchPoint then
			title, tone = "MATCH POINT", "gold"
			sub = if myScore == pointScore and theirScore == pointScore
				then "Next round wins it"
				elseif myScore == pointScore then "You need one more round"
				else "They need one more round"
		elseif round > 1 and tierFor(round - 1).name ~= tier.name then
			-- The round's guns change (Config/Match PHASES; today every round is the full loadout).
			title, tone = "GUNS UP", "gold"
			sub = tier.label
		else
			title = "GET READY"
			sub = tier.label
		end
	elseif phase == "Live" then
		if now - liveSince < FIGHT_MESSAGE_TIME then
			kicker, title = roundTag, "FIGHT"
			if ArenaState.on() then -- no rounds there: the map, and what wins
				local arena = ArenaState.get()
				local map = if arena then ArenaState.map(arena.map) else nil
				local arenaMode = if arena then ArenaConfig.MODES[arena.mode] else nil
				kicker = string.format(
					"%s · %s",
					if map then string.upper(map.name) else "ARENA",
					(arenaMode or ArenaConfig.MODES.ffa).goal
				)
			end
		end
	elseif phase == "SuddenDeath" then
		if now - suddenSince < SUDDEN_DEATH_MESSAGE_TIME then
			kicker, title, sub, tone = roundTag, "SUDDEN DEATH", "Get inside the circle", "danger"
		end
	elseif phase == "RoundEnd" then
		local winner = MatchState.get("RoundWinner") or 0
		local callout = MatchState.get("RoundCallout") :: MatchState.RoundCallout?
		kicker = string.format("ROUND %d", round)
		if winner == 0 then
			title, sub = "DRAW", "No point for either side"
		elseif winner == mine then
			if callout and callout.team == winner then
				local who = if callout.actor then string.upper(callout.actor) .. "  ·  " else ""
				if callout.tag == "CLUTCH" then
					title, tone = "CLUTCH!", "gold"
					kicker = "ROUND WON · " .. string.upper(callout.detail or "")
					sub = who .. scoreLine
				elseif callout.tag == "ACE" then
					title, tone = "ACE!", "gold"
					kicker = "ROUND WON"
					sub = who .. scoreLine
				elseif callout.tag == "FLAWLESS" then
					title, tone = "FLAWLESS!", "ally"
					kicker = "ROUND WON"
						.. (if callout.detail then " · " .. callout.detail else "")
					sub = scoreLine
				elseif callout.tag == "CLOSE CALL" then
					title, tone = "ROUND WON", "ally"
					kicker = "CLOSE CALL · " .. (callout.detail or "")
					sub = scoreLine
				else
					title, sub, tone = "ROUND WON", scoreLine, "ally"
				end
			else
				title, sub, tone = "ROUND WON", scoreLine, "ally"
			end
		else
			if callout and callout.team == winner then
				kicker = string.format("ROUND %d · %s", round, callout.tag)
			end
			title, sub, tone = "ROUND LOST", scoreLine, "enemy"
		end
	elseif phase == "MatchEnd" then
		local won = MatchState.get("MatchWinner") == mine
		kicker, title, sub = "MATCH OVER", if won then "VICTORY" else "DEFEAT", scoreLine
		tone = if won then "gold" else "enemy"
	end
	-- An alert fills the band in a fight when nothing else is showing.
	if title == "" and now < alertUntil and (phase == "Live" or phase == "SuddenDeath") then
		kicker, title, sub, tone = roundTag, alertTitle, alertSub, alertTone
	end
	show(ui, kicker, title, sub, tone)
end

-- Shows a short alert in the notification band for `seconds` (called again
-- to keep it up). Tones: "neutral" | "ally" | "enemy" | "gold" | "danger".
function MatchHudController.alert(title: string, sub: string, tone: string, seconds: number)
	alertTitle, alertSub = title, sub
	alertTone = (if TONE[tone] then tone else "danger") :: any
	alertUntil = os.clock() + seconds
end

-- One life per round, so no Reset Character in a match. SetCore isn't ready
-- right at startup, so it takes a few tries.
local function disableReset()
	for _ = 1, RESET_TRIES do
		local ok = pcall(function()
			StarterGui:SetCore("ResetButtonCallback", false)
		end)
		if ok then
			return
		end
		task.wait(1)
	end
end

-- Roblox's own UI in a match (Config/UiStyle FLAGS): the player list steps
-- aside for the top bar and kill feed, and the chat window moves to the left
-- middle, so nothing of ours sits under either (LihFolk: Safe Areas and Insets).
local function arrangeCoreUi()
	local flags = UiStyle.FLAGS
	if flags.matchHidePlayerList then
		for _ = 1, RESET_TRIES do
			local ok =
				pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.PlayerList, false)
			if ok then
				break
			end
			task.wait(1)
		end
	end
	local window = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
	if window then
		pcall(function()
			(window :: any).VerticalAlignment = (Enum.VerticalAlignment :: any)[flags.matchChatVertical]
		end)
	end
end

function MatchHudController.start()
	task.spawn(arrangeCoreUi)
	if not TestMode.isOn() then
		task.spawn(disableReset)
	end
	MatchState.changed("Phase"):Connect(function()
		local phase = MatchState.phase()
		if phase == "Live" then
			liveSince = os.clock()
		elseif phase == "SuddenDeath" then
			suddenSince = os.clock()
		end
	end)
	-- a missing Studio part leaves the banner off with a warning instead of hanging (code audit 2026-11-27)
	local ui = UiWait.try("round banner (Notify)", bind)
	if not ui then
		return
	end
	while true do
		refresh(ui)
		task.wait(TICK)
	end
end

return MatchHudController
