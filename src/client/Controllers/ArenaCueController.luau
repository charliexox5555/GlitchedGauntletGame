--!strict
-- Somebody's first arena match (vault/01 Design/Arena Release Build.md §7): the practice's cues on the real fight, one at
-- a time in the match's own band: move, shoot, use your power, a power when you respawn. In a duel-side player's first
-- duel (2026-12-03) only "use your power". Each goes once it is done, or
-- after a while, so none of them ever keeps anyone. Who went through the practice only gets the last one. Asks the
-- server nothing and changes nothing but the band.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Health = require(ReplicatedStorage.Shared.Health)
local InputGlyphs = require(ReplicatedStorage.Shared.InputGlyphs)
local MatchState = require(ReplicatedStorage.Shared.MatchState)
local Mods = require(ReplicatedStorage.Shared.Mods)
local OnbConfig = require(ReplicatedStorage.Shared.Config.Onboarding)
local StateValues = require(ReplicatedStorage.Shared.StateValues)

local ArenaState = require(script.Parent.Parent.Util.ArenaState)
local UiSound = require(script.Parent.Parent.Util.UiSound)
local DraftController = require(script.Parent.DraftController)
local InputController = require(script.Parent.InputController)
local MatchHudController = require(script.Parent.MatchHudController)
local ModController = require(script.Parent.ModController)

local ArenaCueController = {}

local CUES = OnbConfig.CUES
local player = Players.LocalPlayer

type Cue = {
	title: string,
	tone: string,
	sub: () -> string,
	begin: () -> (),
	done: () -> boolean,
	ready: (() -> boolean)?, -- waits for this before it shows
}

local function keyed(touch: string, pad: string, keys: string): string
	local mode = InputGlyphs.mode()
	return if mode == "Touch" then touch elseif mode == "Gamepad" then pad else keys
end

local function root(): BasePart?
	local part = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if part and part:IsA("BasePart") then part else nil
end

-- The first slot that holds a power (nil: none yet).
local function powerSlot(): number?
	for slot = 1, 3 do
		if ModController.slot(slot).id ~= nil then
			return slot
		end
	end
	return nil
end

local function number(name: string): number
	local v = StateValues.get(player, name)
	return if typeof(v) == "number" then v else 0
end

local from = Vector3.zero
local charges = 0
local owedSeen = 0

local MOVE: Cue = {
	title = "MOVE",
	tone = "neutral",
	sub = function()
		return keyed("Drag the left side", "Left stick", "W A S D")
	end,
	begin = function()
		local r = root()
		from = if r then r.Position else Vector3.zero
	end,
	done = function()
		local r = root()
		return r ~= nil and ((r.Position - from) * Vector3.new(1, 0, 1)).Magnitude >= CUES.moveStuds
	end,
}
local SHOOT: Cue = {
	title = "SHOOT",
	tone = "neutral",
	sub = function()
		return keyed(
			"Drag to aim, then press FIRE",
			`Aim and press {InputGlyphs.padName(Enum.KeyCode.ButtonR2)}`,
			"Aim and click"
		)
	end,
	begin = function() end,
	done = function()
		return InputController.isDown("Fire")
	end,
}
local POWER: Cue = {
	title = "USE YOUR POWER",
	tone = "ally",
	sub = function()
		local slot = powerSlot()
		if not slot then
			return ""
		end
		local view = ModController.slot(slot)
		local def = view.id and Mods.def(view.id)
		local name = if def then def.name else "it"
		return keyed(
			`Tap {name}`,
			`Press {ModController.keyLabel(slot)} for {name}`,
			`Press {ModController.keyLabel(slot)} for {name}`
		)
	end,
	begin = function()
		local slot = powerSlot()
		charges = if slot then ModController.slot(slot).charges else 0
	end,
	done = function()
		local slot = powerSlot()
		return slot == nil or ModController.slot(slot).charges < charges
	end,
	ready = function()
		local slot = powerSlot()
		return slot ~= nil and ModController.slot(slot).charges > 0
	end,
}
local RESPAWN: Cue = {
	title = "A NEW POWER IS WAITING",
	tone = "gold",
	sub = function()
		return "You pick it when you respawn"
	end,
	begin = function()
		owedSeen = number("ArenaOwed")
	end,
	done = function()
		return number("ArenaOwed") < owedSeen
	end,
	ready = function()
		return number("ArenaOwed") > 0
	end,
}

local function due(arena: boolean): { Cue }
	if number("Matches") > 0 then
		return {}
	end
	local side = StateValues.get(player, "OnbSide")
	if not arena then
		-- a duel-side player's first duel: Frost came already on, so only its key (Config/Onboarding CUES.duel)
		return if side == "duel" and MatchState.get("Mode") == OnbConfig.BEGINNER_MODE
			then { POWER }
			else {}
	end
	return if side == "straight" then { MOVE, SHOOT, POWER, RESPAWN } else { RESPAWN }
end

-- In the fight, nothing over it.
local function clear(): boolean
	return MatchState.phase() == "Live"
		and Health.isAlive(player.Character)
		and not DraftController.isOpen()
		and player:GetAttribute("DuelLoading") ~= true
		and player:GetAttribute("LoadingScreen") ~= true
end

function ArenaCueController.start()
	local arena = ArenaState.on()
	if not (if arena then CUES.on else CUES.duel) then
		return
	end
	while StateValues.get(player, "DataReady") ~= true do
		task.wait(0.5)
	end
	while not clear() do
		task.wait(0.2) -- (their side is in the save by then)
	end
	local list = due(arena)
	for _, cue in list do
		while not clear() or (cue.ready ~= nil and not cue.ready()) do
			task.wait(0.2)
		end
		task.wait(CUES.beat)
		cue.begin()
		local shown = 0
		while shown < CUES.longest and not cue.done() do
			if clear() then
				MatchHudController.setLesson(cue.title, cue.sub(), cue.tone)
				shown += 0.1
			else
				MatchHudController.setLesson(nil, "", "neutral")
				if cue == RESPAWN and cue.done() then
					break
				end
			end
			task.wait(0.1)
		end
		MatchHudController.setLesson(nil, "", "neutral")
		if shown < CUES.longest then
			UiSound.play("Score")
		end
	end
end

return ArenaCueController
