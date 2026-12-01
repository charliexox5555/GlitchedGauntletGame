--!strict
-- The practice lane on screen (vault/01 Design/First Session.md; server: Services/LessonService): one short cue at a
-- time in the match's own notification band, four step pips over it, a pointer on the real control to press, a ring
-- under the rival after a missed throw, and SKIP. It draws the server's MatchState "Lesson" step and decides nothing.
-- Every word follows the input in use (touch, keyboard, controller) and the player's own bindings, also when it
-- changes half way. Screen: UI.Match.Lesson (tools/studio/BuildLessonUi.luau).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.Lesson)
local Fighters = require(ReplicatedStorage.Shared.Util.Fighters)
local Health = require(ReplicatedStorage.Shared.Health)
local InputGlyphs = require(ReplicatedStorage.Shared.InputGlyphs)
local MatchState = require(ReplicatedStorage.Shared.MatchState)
local Mods = require(ReplicatedStorage.Shared.Mods)
local Net = require(ReplicatedStorage.Shared.Net)
local Teams = require(ReplicatedStorage.Shared.Mods.Teams)
local UiMotion = require(ReplicatedStorage.Shared.UiMotion)
local VfxTextures = require(ReplicatedStorage.Shared.Config.VfxTextures)

local DraftController = require(script.Parent.DraftController)
local InputController = require(script.Parent.InputController)
local MatchHudController = require(script.Parent.MatchHudController)
local ModController = require(script.Parent.ModController)
local DraftScreen = require(script.Parent.Parent.Util.DraftScreen)
local TouchHud = require(script.Parent.Parent.Util.TouchHud)
local UiSound = require(script.Parent.Parent.Util.UiSound)
local WaitGui = require(script.Parent.Parent.Util.WaitGui)

local LessonController = {}

local player = Players.LocalPlayer

local GOLD = Color3.fromHex("FFC83D")
local WHITE = Color3.fromHex("F4F6F9")
local FROST = Color3.fromHex("8FE3FF")
local BOB = 6 -- px the pointer moves

type Lesson = {
	step: string,
	n: number,
	of: number,
	hint: string?,
	at: number,
	power: string, -- the power this step is about ("" none) and its slot
	slot: number,
}
-- The steps that end with the round's own sound.
local PICKS: { [string]: boolean } = { pick1 = true, pick2 = true, pick3 = true, pick4 = true }
local THROWS: { [string]: boolean } = { frost = true, burn = true, glitch = true }
type Ui = {
	gui: ScreenGui,
	pipsFrame: Frame,
	pips: { ImageLabel },
	skip: GuiButton,
	pointer: Frame,
	pointerLabel: TextLabel,
}

local function state(): Lesson?
	local s = MatchState.get("Lesson")
	return if typeof(s) == "table" and typeof(s.step) == "string" then s :: any else nil
end

local function isLesson(): boolean
	return MatchState.get("Mode") == Config.MODE
end

-- The screen is clear to read a cue: no loading cover, backdrop or card on it.
local function clear(): boolean
	return player:GetAttribute("LoadingScreen") ~= true
		and player:GetAttribute("DuelLoading") ~= true
		and player:FindFirstChildOfClass("PlayerGui") ~= nil
		and (player.PlayerGui :: Instance):FindFirstChild("MatchBackdrop") == nil
end

local function fireName(): string
	local mode = InputGlyphs.mode()
	if mode == "Gamepad" then
		return InputGlyphs.padName(Enum.KeyCode.ButtonR2)
	end
	return "Click"
end

-- The key or pad button that skips ("" on touch: the button itself).
local function skipKey(): string
	local mode = InputGlyphs.mode()
	if mode == "Touch" then
		return ""
	end
	local keys, pad = InputGlyphs.keysFor("RangeLeave")
	if mode == "Gamepad" then
		return if pad[1] then InputGlyphs.padName(pad[1]) else ""
	end
	return if keys[1] then InputGlyphs.keyName(keys[1]) else ""
end

-- How to throw the step's power, in the input in use. `target`: what to aim at.
local function throwWords(s: Lesson, power: string, again: boolean): string
	local mode = InputGlyphs.mode()
	local held = ModController.heldSlot() == s.slot
	local where = if again then "their feet" else "the rival"
	if mode == "Touch" then
		return if held
			then (if again then "Aim at their feet and let go" else "Let go to throw")
			else `Aim at {where} and tap {power}`
	elseif held then
		return if mode == "Gamepad"
			then `Aim at {where} and press {fireName()}`
			else `Aim at {where} and click to throw`
	end
	return `Press {ModController.keyLabel(s.slot)} for {power}`
end

-- The band's two lines for a step.
local function words(s: Lesson): (string, string, string)
	local mode = InputGlyphs.mode()
	local touch = mode == "Touch"
	local def = Mods.def(s.power)
	local power = if def then def.name else s.power
	if s.step == "hit" and s.hint == "landed" then
		-- gone again before the card opens over it
		local shown = Workspace:GetServerTimeNow() - s.at < Config.PICK_BEAT - 0.35
		return if shown then "NICE SHOT" else "", "", "ally"
	elseif s.step == "hit" then
		return "HIT THE TARGET",
			if touch
				then "Drag to aim, then press FIRE"
				elseif mode == "Gamepad" then `Aim and press {fireName()}`
				else "Aim and click to shoot",
			"neutral"
	elseif s.hint == "won" and Workspace:GetServerTimeNow() - s.at > Config.WON_TIME - 0.35 then
		return "", "", "gold" -- (gone before the card opens over it)
	elseif s.hint == "won" then
		return "TARGET DOWN",
			if s.step == "down1"
				then "You pick a new power every time you respawn"
				else "Now turn a power Glitched",
			"gold"
	elseif THROWS[s.step] then
		local again = s.hint == "miss"
		local title = if s.step == "frost"
			then "SLOW THE RIVAL"
			elseif s.step == "burn" then "BURN THE RIVAL"
			elseif s.power == Config.FIRST then "FREEZE THEM SOLID"
			else "SPLIT THE FIRE"
		return if again then "TRY AGAIN" else title,
			throwWords(s, power, again),
			if s.step == "glitch" then "gold" else "ally"
	elseif s.step == "down1" then
		return "TAKE THEM DOWN",
			if s.hint == "again" then "Shoot the rival" else "They're slowed. Shoot!",
			"gold"
	elseif s.step == "down2" then
		return "TAKE THEM DOWN",
			if s.hint == "again"
				then "Use both powers and your gun"
				else "They're burning. Finish it!",
			"gold"
	elseif s.step == "move" then
		if s.hint == "landed" then
			if Workspace:GetServerTimeNow() - s.at > Config.MOVE_BEAT - 0.35 then
				return "", "", "ally"
			end
			return "NICE MOVE", "", "ally"
		end
		return if s.power == "Dash" then "DASH" else "JUMP HIGH",
			if touch
				then (if s.power == "Dash" then `Move and tap {power}` else `Tap {power}`)
				else (if s.power == "Dash"
					then `Move and press {ModController.keyLabel(s.slot)}`
					else `Press {ModController.keyLabel(s.slot)}`),
			"ally"
	elseif s.step == "finish" then
		return "FINISH THEM",
			if s.hint == "again"
				then "Shoot the rival with everything you have"
				elseif s.power == Config.FIRST then "They're frozen. Shoot!"
				else "They're burning. Shoot!",
			"gold"
	elseif s.step == "done" then
		return "YOU'RE READY", "Into the arena", "gold"
	end
	return "", "", "neutral"
end

-- The rival's body (the only enemy here).
local function rival(): Model?
	for _, body in Fighters.bodies() do
		local team = Teams.of(body)
		if team ~= nil and team ~= Teams.of(player) and Health.isAlive(body) then
			return body
		end
	end
	return nil
end

-- A flat ring on the floor under the rival: where a throw should land.
local ring: Part? = nil
local function showRing(on: boolean)
	if not on then
		if ring then
			ring:Destroy()
			ring = nil
		end
		return
	end
	local body = rival()
	local root = body and body:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return
	end
	local p = ring
	if not p then
		p = Instance.new("Part")
		local made = p :: Part
		made.Name = "LessonRing"
		made.Anchored = true
		made.CanCollide, made.CanQuery, made.CanTouch = false, false, false
		made.CastShadow = false
		made.Transparency = 1
		made.Size = Vector3.new(11, 0.05, 11)
		local decal = Instance.new("Decal")
		decal.Face = Enum.NormalId.Top
		decal.Texture = VfxTextures.MOD_RING_DASHED
		decal.Color3 = FROST
		decal.Parent = made
		made.Parent = Workspace:FindFirstChild("Effects") or Workspace
		ring = made
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	params.FilterDescendantsInstances = { body :: Instance }
	local hit = Workspace:Raycast(root.Position, Vector3.new(0, -12, 0), params)
	local at = if hit then hit.Position else root.Position - Vector3.new(0, 3, 0)
	local live = ring
	if live then
		live.CFrame = CFrame.new(at + Vector3.new(0, 0.08, 0))
	end
end

-- The control to point at and the word on the chip.
local function pointAt(s: Lesson): (GuiObject?, string)
	if PICKS[s.step] then
		-- a card is always up already: the one thing to learn is that LOCK IN confirms it
		return if DraftController.isOpen() then DraftScreen.lockButton() else nil,
			if InputGlyphs.mode() == "Touch" then "TAP" else "LOCK IN"
	end
	if not TouchHud.active() then
		return nil, "" -- keyboard and controller: the band names the button and the HUD slot pulses
	end
	if s.step == "hit" then
		return if s.hint == nil then TouchHud.find("FireButton") else nil, "FIRE"
	elseif (THROWS[s.step] or (s.step == "move" and s.hint == nil)) and s.slot > 0 then
		local view = ModController.slot(s.slot)
		local held = ModController.heldSlot() == s.slot
		return if view.charges > 0 and not held then TouchHud.find(`Mod{s.slot}Button`) else nil,
			"TAP"
	end
	return nil, ""
end

local function bind(): Ui
	local gui = WaitGui("Lesson") :: ScreenGui
	local root = gui:WaitForChild("Root")
	local pipsFolder = root:WaitForChild("Pips")
	local pips: { ImageLabel } = {}
	for i = 1, 4 do
		pips[i] = pipsFolder:WaitForChild("Pip" .. i) :: ImageLabel
	end
	local pointer = root:WaitForChild("Pointer") :: Frame
	return {
		gui = gui,
		pipsFrame = pipsFolder :: Frame,
		pips = pips,
		skip = root:WaitForChild("Skip") :: GuiButton,
		pointer = pointer,
		pointerLabel = pointer:WaitForChild("Chip"):WaitForChild("Label") :: TextLabel,
	}
end

function LessonController.start()
	local ui = bind()
	local seen = ""
	local wonSeen = ""
	local skipped = false

	local face = ui.skip:WaitForChild("Face") :: GuiObject
	local skipLabel = face:WaitForChild("Label") :: TextLabel
	local function skip()
		if skipped or not ui.gui.Enabled or not ui.skip.Visible then
			return
		end
		skipped = true
		UiSound.play("Back")
		Net.event("Lesson"):FireServer("Skip")
		task.delay(3, function()
			skipped = false -- (still here: the request was lost)
		end)
	end
	UiMotion.button(ui.skip, face:WaitForChild("Pop") :: UIScale, skip)
	-- The mouse is locked in first person, so a key and a pad button too: the range's leave control (Config/Input
	-- RangeLeave, rebindable). Not over the card, where the D-pad moves between picks.
	InputController.onPressed("RangeLeave", function()
		if isLesson() and not DraftController.isOpen() then
			skip()
		end
	end)

	local held = false -- the band is this lane's
	RunService.RenderStepped:Connect(function()
		local s = if isLesson() then state() else nil
		local on = s ~= nil and s.step ~= "arrive" and clear()
		ui.gui.Enabled = on
		if not s or not on then
			if s or held then -- (elsewhere the band isn't the lane's: ArenaCueController)
				held = s ~= nil
				MatchHudController.setLesson(if s then "" else nil, "", "neutral")
			end
			showRing(false)
			return
		end
		held = true
		if s.step ~= seen then
			-- the step just passed: the same cues a match uses for a point and a win
			if seen == "hit" or THROWS[seen] or seen == "move" then
				UiSound.play("Score")
			elseif s.step == "done" then
				UiSound.play("RoundWon")
			end
			seen = s.step
			if s.step == "hit" then
				Net.event("Lesson"):FireServer("Ready")
				-- level, down the lane: the first-person camera came out of the lobby looking at the floor, and the
				-- cue's band covered the rival
				local at = player.Character and player.Character:GetAttribute("ArenaCFrame")
				local camera = Workspace.CurrentCamera
				if typeof(at) == "CFrame" and camera then
					camera.CFrame = CFrame.lookAt(
						camera.CFrame.Position,
						camera.CFrame.Position + at.LookVector
					)
				end
			end
		end
		if s.hint == "won" and wonSeen ~= s.step then
			wonSeen = s.step
			UiSound.play("RoundWon")
		end
		-- the draft screen has the middle while the card is up
		if DraftController.isOpen() then
			MatchHudController.setLesson("", "", "neutral")
		else
			local title, sub, tone = words(s)
			MatchHudController.setLesson(title, sub, tone)
		end
		for i, pip in ui.pips do
			local done = i < s.n or s.step == "done"
			local now = i == s.n
			pip.ImageColor3 = if now then GOLD else WHITE
			pip.ImageTransparency = if now or done then 0 else 0.7
		end
		ui.pipsFrame.Visible = not DraftController.isOpen()
		local key = skipKey()
		skipLabel.Text = if key == "" then "SKIP »" else `SKIP  [{key}]`
		ui.skip.Visible = s.step ~= "done"
		showRing(THROWS[s.step] == true and s.hint == "miss")

		local target, label = pointAt(s)
		if target and target.Visible and target.AbsoluteSize.X > 0 then
			local bob = if UiMotion.reduced()
				then 0
				else BOB * (0.5 + 0.5 * math.sin(os.clock() * 5))
			local origin = ui.gui.AbsolutePosition
			ui.pointerLabel.Text = label
			ui.pointer.Position = UDim2.fromOffset(
				target.AbsolutePosition.X + target.AbsoluteSize.X / 2 - origin.X,
				target.AbsolutePosition.Y - origin.Y - 4 - bob
			)
			ui.pointer.Visible = true
		else
			ui.pointer.Visible = false
		end
	end)
end

return LessonController
