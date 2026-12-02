--!strict
-- Touch controls (vault/02 Art/UI Mobile Controls.md): drives the Studio-built
-- UI.Match.Touch screen (tools/studio/BuildTouchScreen.luau).
--   * Our own floating stick in the left zone (Roblox's thumbstick and jump
--     button are hidden). It moves the character with Player:Move. Its base
--     stays where the thumb landed for the whole touch, like Roblox's dynamic
--     thumbstick that RIVALS uses (Config/TouchControls STICK): past the ring
--     is full speed, easing back slows down smoothly. Pushing well past the
--     ring straight ahead locks sprint. The stick zone blocks the camera.
--   * Fire, Aim and the Mods let the camera turn through them (owner: "you
--     should be able to fire and look around"; Settings CAMERA THROUGH
--     BUTTONS): those buttons are not interactable, so Roblox's camera module
--     still pans the touch. Every other button keeps its touch, so tapping
--     Jump or Reload never jerks the view. This controller hit-tests every
--     touch itself and fires the input actions.
--   * Aim and Sprint are toggles (owner). Aim only shows for guns that can
--     aim; on a gun with an alt fire (Classic's right click) it holds the alt
--     fire instead. Sprint hides while Auto Sprint is on (Settings).
--   * Slide slides while running, else toggles crouch. Jump is held.
--   * A held button lights up.
-- Phones use the screen as built; tablets shrink every cluster (TABLET).
-- Layout rules: vault/04 Tech/UI Architecture.md §5.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local CoreUi = require(ReplicatedStorage.Shared.CoreUi)
local Health = require(ReplicatedStorage.Shared.Health)
local MatchState = require(ReplicatedStorage.Shared.MatchState)
local PlayerSettings = require(ReplicatedStorage.Shared.PlayerSettings)
local InputMode = require(ReplicatedStorage.Shared.InputMode)
local SettingsApply = require(ReplicatedStorage.Shared.SettingsApply)
local TouchControls = require(ReplicatedStorage.Shared.Config.TouchControls)
local TouchLayout = require(ReplicatedStorage.Shared.TouchLayout)
local UiMotion = require(ReplicatedStorage.Shared.UiMotion)
local Weapons = require(ReplicatedStorage.Shared.Config.Weapons)
local ArenaArt = require(script.Parent.Parent.Util.ArenaArt)
local ArenaState = require(script.Parent.Parent.Util.ArenaState)
local TouchHud = require(script.Parent.Parent.Util.TouchHud)
local InputController = require(script.Parent.InputController)
local MovementController = require(script.Parent.MovementController)
local MovementSim = require(ReplicatedStorage.Shared.Simulation.Movement)

local lobbyOnly = script.Parent.Parent:GetAttribute("LobbyOnly") == true
local ModController = if lobbyOnly then nil else require(script.Parent.ModController)
local ModHudController = if lobbyOnly then nil else require(script.Parent.ModHudController)
local ScoreboardController = if lobbyOnly then nil else require(script.Parent.ScoreboardController)

local TouchController = {}

local player = Players.LocalPlayer

local STICK = TouchControls.STICK
local HIT_SLOP = TouchControls.HIT_SLOP
local SLIDE_PRESS = TouchControls.SLIDE_PRESS
local HIDDEN_PHASES: { [string]: boolean } =
	{ Vote = true, Draft = true, Replay = true, MatchEnd = true }
local LOBBY_COVERS = { "LobbyMenuBlocksMovement", "LoadingScreen", "DuelLoading" }
local LOBBY_CONTENT: { [string]: { [string]: boolean } } = {
	Root = { Stick = true, StickZone = true, LeftCluster = true, RightCluster = true },
	LeftCluster = { StickRest = true },
	RightCluster = { JumpButton = true, SlideButton = true },
}

local PLATE = Color3.fromHex("10141B")
local WHITE = Color3.fromHex("F4F6F9")
local PRESSED = Color3.fromHex("3B4454") -- a held button's lit plate
local SPRINT_NUB = Color3.fromHex("FFE07D") -- subtle warm gold feedback while sprinting
local REST = 0.45
local PRESS = TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local MOD_SLOT: { [string]: number } = { Mod1Button = 1, Mod2Button = 2, Mod3Button = 3 }

-- Buttons that simply hold an input action while touched.
local HOLD: { [string]: string } = {
	FireButton = "Fire",
	ReloadButton = "Reload",
	Mod1Button = "Mod1",
	Mod2Button = "Mod2",
	Mod3Button = "Mod3",
	PrimaryButton = "Primary",
	SecondaryButton = "Secondary",
	MeleeButton = "Melee",
	QuickMeleeButton = "QuickMelee",
	InspectButton = "Inspect",
}

local gui: ScreenGui? = nil
local connections: { RBXScriptConnection } = {}
local root: Frame? = nil
local stick: Frame? = nil
local nub: Frame? = nil
local lock: ImageLabel? = nil

local stickInput: InputObject? = nil -- the touch (or Studio mouse) driving the stick
local origin = Vector2.zero
local moveVector = Vector2.zero -- the move sent this frame, eased toward...
local stickTarget = Vector2.zero -- ...where the thumb is (0-1 push, camera-relative)
local pushed = false -- the stick is past the lock distance, straight ahead
local wasMoving = false
local lockSince: number? = nil
local standSince: number? = nil -- a latched crouch with the stick pushed full ahead since
local jumpHeld = false
local slidePulse = 0
local aimOn, sprintOn, crouchOn = false, false, false
local aimMode: "toggle" | "alt" | "none" = "toggle"
local autoSprint = true
local settingsValues: { [string]: any }? = nil -- the published Settings (PlayerSettings.read)

local refreshVisible: () -> () = function() end -- set in start (refresh)
local touching: { [InputObject]: string } = {} -- a touch → the button it started on

local function connect(signal: RBXScriptSignal, callback: (...any) -> ())
	table.insert(connections, signal:Connect(callback))
end

local function setAction(name: string, value: boolean)
	local ok, action = pcall(InputController.action, name)
	if ok and action:GetState() ~= value then
		action:Fire(value)
	end
end

local function faceOf(name: string): (Frame?, ImageLabel?)
	local b = TouchHud.find(name)
	local face = b and b:FindFirstChild("Face")
	if not face or not face:IsA("Frame") then
		return nil, nil
	end
	local icon = face:FindFirstChild("Icon")
	return face, if icon and icon:IsA("ImageLabel") then icon else nil
end

-- A button's look from its state: a toggle that's on = a solid light plate
-- with a dark icon; held down = a lit plate (owner: "buttons should have a
-- highlight while clicking them"); else the resting dark plate.
local toggled: { [string]: boolean } = {}
local pressed: { [string]: boolean } = {}
local function paint(name: string)
	local face, icon = faceOf(name)
	local on = toggled[name] == true
	if face then
		-- the player's opacity (Settings → TOUCH) scales every state
		local a = TouchLayout.alpha(TouchHud.find(name))
		face.BackgroundColor3 = if on then WHITE elseif pressed[name] then PRESSED else PLATE
		local t = if on
			then (if pressed[name] then 0.2 else 0.06)
			elseif pressed[name] then 0.12
			else REST
		face.BackgroundTransparency = 1 - (1 - t) * a
		local press = face:FindFirstChild("Press")
		if press and press:IsA("UIScale") and (not lobbyOnly or not UiMotion.reduced()) then
			TweenService:Create(press, PRESS, { Scale = if pressed[name] then 0.94 else 1 }):Play()
		end
	end
	if icon and name ~= "FireButton" then
		icon.ImageColor3 = if on then PLATE else WHITE
	end
end

local function showOn(name: string, on: boolean)
	toggled[name] = on
	paint(name)
end

local function setAim(on: boolean)
	aimOn = on
	setAction("Aim", on)
	showOn("AimButton", on and aimMode == "toggle")
end

local function setSprint(on: boolean)
	sprintOn = on
	setAction("Sprint", on)
	showOn("SprintButton", on)
	if lock then
		lock.ImageTransparency = if on then 0 else 0.35
	end
end

local function setCrouch(on: boolean)
	crouchOn = on
	setAction("Crouch", on)
	showOn("SlideButton", on)
end

local function resetToggles()
	slidePulse += 1
	if not lobbyOnly then
		setAim(false)
	end
	setSprint(false)
	setCrouch(false)
	jumpHeld = false
end

-- Screen point of an input, in the same space as GuiObject.AbsolutePosition.
-- (Measured in Studio 2026-11-25: InputObject.Position and AbsolutePosition
-- both start under Roblox's top bar. Adding GetGuiInset here drew the stick
-- 58 px below the thumb.)
local function guiPoint(input: InputObject): Vector2
	return Vector2.new(input.Position.X, input.Position.Y)
end

-- The stick ---------------------------------------------------------------------

local function placeStick(at: Vector2, faint: boolean)
	local s, r = stick, root
	if not s or not r then
		return
	end
	local p = at - r.AbsolutePosition
	s.Position = UDim2.fromOffset(p.X, p.Y)
	s.BackgroundTransparency = if faint then 0.8 else 0.6
	local n = nub
	if n then
		n.Position = UDim2.fromScale(0.5, 0.5)
		n.BackgroundTransparency = if faint then 0.55 else 0.12
		if faint then
			n.BackgroundColor3 = WHITE
		end
	end
end

local function restPoint(): Vector2?
	local rest = TouchHud.find("StickRest")
	return if rest then rest.AbsolutePosition + rest.AbsoluteSize / 2 else nil
end

local function releaseStick()
	stickInput = nil
	stickTarget = Vector2.zero
	if lobbyOnly then
		moveVector = Vector2.zero -- the lobby glide already handles braking
	end
	pushed = false
	lockSince = nil
	local at = restPoint()
	if at then
		placeStick(at, true)
	end
end

local function dragStick(at: Vector2)
	local s, n = stick, nub
	if not s or not n then
		return
	end
	local radius = s.AbsoluteSize.X / 2
	if radius <= 0 then
		return
	end
	-- The base never moves during a touch (owner 2026-11-25: a base that
	-- followed the thumb made easing back read as reversing). Past the ring
	-- the nub sits on its edge and the move is full speed that way.
	local delta = at - origin
	local dist = delta.Magnitude
	local dir = if dist > 1e-3 then delta / dist else Vector2.zero
	local clamped = if dist > radius then dir * radius else delta
	n.Position = UDim2.new(0.5, math.round(clamped.X), 0.5, math.round(clamped.Y))
	-- Speed from how far the thumb is from the base: nothing inside the dead
	-- zone, then a smooth rise to full at fullSpeedAt (a radial rescale, so
	-- the first step out of the dead zone starts from zero, not with a jump).
	local mag = dist / radius
	if mag <= STICK.deadZone then
		stickTarget = Vector2.zero
	else
		local u = math.clamp((mag - STICK.deadZone) / (STICK.fullSpeedAt - STICK.deadZone), 0, 1)
		stickTarget = dir * (u ^ STICK.speedCurve)
	end
	-- Sprint lock (timed in step, so a thumb held still past the ring locks too).
	pushed = not autoSprint and dist > radius * STICK.lockPush and dir.Y <= STICK.lockAhead
	if not pushed and sprintOn and stickTarget.Y > STICK.unlockBack then
		setSprint(false)
	end
end

local function alive(): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and Health.isAlive(humanoid)
end

-- The move eases to where the thumb is (STICK.ease). The Humanoid only takes a direction (MoveDirection is unit
-- length): the speed comes from the push, in the movement simulation.
local function easeStick(dt: number)
	local rate = if stickTarget.Magnitude > 0 then STICK.ease else STICK.easeStop
	moveVector = moveVector:Lerp(stickTarget, 1 - math.exp(-rate * dt))
	if (moveVector - stickTarget).Magnitude < 0.02 then
		moveVector = stickTarget
	end
	if not lobbyOnly then
		-- Nothing on the stick: keys and pads move at full speed.
		MovementSim.setOwnPush(
			if moveVector == Vector2.zero and not stickInput then 1 else moveVector.Magnitude
		)
	end
end

local wasAlive = true
local function step(dt: number)
	local nowAlive = alive()
	if nowAlive ~= wasAlive then
		wasAlive = nowAlive
		task.defer(refreshVisible)
	end
	local g = gui
	if not g or not g.Enabled then
		return
	end
	local held = stickInput
	if lobbyOnly and held then
		local inputState = held.UserInputState
		if inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
			releaseStick()
		end
	end
	local n = nub
	if stickInput and n then
		local tint = if MovementController.getState() == "Sprint" then SPRINT_NUB else WHITE
		if n.BackgroundColor3 ~= tint then
			n.BackgroundColor3 = tint
		end
	end
	easeStick(dt)
	-- A latched crouch under AUTO SPRINT has no Sprint button to stand up with: a full push ahead does it.
	if crouchOn and moveVector.Y < -STICK.standPush then
		local now = os.clock()
		standSince = standSince or now
		if now - standSince >= STICK.standAfter then
			standSince = nil
			setCrouch(false)
		end
	else
		standSince = nil
	end
	if lobbyOnly then
		MovementController.setLobbyTouchMove(moveVector)
	else
		local moving = moveVector.Magnitude > 0
		local body = player.Character
		if
			(moving or wasMoving)
			and body
			and body.Parent
			and body:FindFirstChildOfClass("Humanoid")
		then
			-- Camera-relative, like Roblox's own stick (screen y down = backwards).
			player:Move(Vector3.new(moveVector.X, 0, moveVector.Y), true)
		end
		wasMoving = moving
	end
	if pushed then
		local now = os.clock()
		lockSince = lockSince or now
		if not sprintOn and now - lockSince >= STICK.lockHold then
			setSprint(true)
		end
	else
		lockSince = nil
	end
	if jumpHeld then
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.Jump = true
		end
	end
end

-- Buttons -------------------------------------------------------------------------

local function down(name: string)
	pressed[name] = true
	paint(name)
	if lobbyOnly then
		local face = faceOf(name)
		if face then
			UiMotion.confirmPress(face)
		end
	end
	local action = HOLD[name]
	if action then
		setAction(action, true)
	elseif name == "AimButton" and ModController then
		if ModController.heldSlot() ~= 0 then
			ModController.useAlt()
			return
		end
		if aimMode == "alt" then
			setAction("Aim", true) -- the gun's alt fire (Classic's right click)
		else
			setAim(not aimOn)
		end
	elseif name == "SprintButton" then
		setSprint(not sprintOn)
	elseif name == "SlideButton" then
		local state = MovementController.getState()
		if aimOn and moveVector.Y < -0.35 then
			setAim(false) -- sliding out of the sights, not a duck (an aimed run can't slide)
		end
		if state ~= "Slide" then
			local sprintingForward = (autoSprint or sprintOn)
				and moveVector.Y < -0.35
				and state ~= "Crouch"
			if (state == "Sprint" or sprintingForward) and not crouchOn then
				-- A short press: the movement code slides from a run.
				setAction("Crouch", true)
				slidePulse += 1
				local pulse = slidePulse
				task.delay(SLIDE_PRESS, function()
					if slidePulse == pulse and not crouchOn then
						setAction("Crouch", false)
					end
				end)
			else
				setCrouch(not crouchOn)
			end
		end
	elseif name == "JumpButton" then
		if crouchOn then
			setCrouch(false)
		end
		jumpHeld = true
		MovementController.requestJump() -- buffered + coyote time, like a key press
	elseif name == "ModAltButton" and ModController then
		ModController.useAlt()
	elseif name == "ScoreboardButton" and ScoreboardController then
		local face = faceOf(name)
		if face and ArenaState.on() then
			UiMotion.confirmPress(face)
		end
		ScoreboardController.setHeld(true)
	end
end

local function up(name: string)
	pressed[name] = false
	paint(name)
	local action = HOLD[name]
	if action then
		setAction(action, false)
	elseif name == "AimButton" and aimMode == "alt" then
		setAction("Aim", false)
	elseif name == "JumpButton" then
		jumpHeld = false
	elseif name == "ScoreboardButton" and ScoreboardController then
		ScoreboardController.setHeld(false)
	end
end

local function shown(o: GuiObject): boolean
	local g = gui
	local node: Instance? = o
	while node and node ~= g do
		if node:IsA("GuiObject") and not node.Visible then
			return false
		end
		node = node.Parent
	end
	return node == g
end

-- The touch button a touch starts on, from Roblox's own hit-test:
-- GetGuiObjectsAtPosition takes InputObject.Position as it is, so it lines
-- up on every device (owner 2026-11-22: on a phone our own maths with
-- GetGuiInset was off and taps missed). A visible button or an Active frame
-- from another screen on top (a menu) wins.
local isButton: { [Instance]: boolean } = {}
local function ownerButton(o: Instance): GuiButton?
	local node: Instance? = o
	while node and node ~= gui do
		if isButton[node] then
			return node :: GuiButton
		end
		node = node.Parent
	end
	return nil
end

local SLOP_BUTTONS: { [string]: boolean } = {
	FireButton = true,
	JumpButton = true,
	AimButton = true,
	SlideButton = true,
	ReloadButton = true,
	Mod1Button = true,
	Mod2Button = true,
	Mod3Button = true,
	ModAltButton = true,
	QuickMeleeButton = true,
}

-- The combat circles: a touch inside one, or just outside (within HIT_SLOP),
-- presses the nearest. Plain circle maths, so a
-- miss (most camera swipes) costs one GUI query instead of seventeen.
local slopList: { GuiButton } = {}
local function nearestSlop(at: Vector2): GuiButton?
	local best: GuiButton? = nil
	local bestGap = HIT_SLOP
	for _, b in slopList do
		if b.Visible and shown(b) then
			local size = b.AbsoluteSize
			local centre = b.AbsolutePosition + size / 2
			local gap = (at - centre).Magnitude - math.min(size.X, size.Y) / 2
			if gap <= bestGap then
				best, bestGap = b, gap
			end
		end
	end
	return best
end

local function hitFor(input: InputObject): GuiButton?
	local g = gui
	local pg = player:FindFirstChildOfClass("PlayerGui")
	if not g or not pg then
		return nil
	end
	local ok, list = pcall(function()
		return pg:GetGuiObjectsAtPosition(input.Position.X, input.Position.Y)
	end)
	if not ok then
		return nil
	end
	local inStickZone = false
	for _, o in list do
		local mine = ownerButton(o)
		if mine then
			-- A combat circle's square box overlaps its neighbours' corners:
			-- the nearest circle wins there.
			if SLOP_BUTTONS[mine.Name] then
				local near = nearestSlop(guiPoint(input))
				if near then
					return near
				end
			end
			return if shown(mine) then mine else nil
		end
		if o.Name == "StickZone" and o:IsDescendantOf(g) then
			inStickZone = true
		elseif not o:IsDescendantOf(g) and o.Visible and (o.Active or o:IsA("GuiButton")) then
			return nil -- another screen's control is on top
		end
	end
	if inStickZone then
		return nil
	end
	return nearestSlop(guiPoint(input))
end

local function isPointer(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.Touch
		or (RunService:IsStudio() and input.UserInputType == Enum.UserInputType.MouseButton1)
end

-- Per-gun Aim: hidden on guns that can't aim; an alt-fire hold on guns whose
-- right click is an alt fire (noAds + altFire, e.g. Classic); else the toggle.
local aimedWith: string? = nil
local function refreshAim()
	if not gui then
		return
	end
	local id = TouchHud.heldWeaponId()
	local def = if id then Weapons.get(id) else nil
	if id ~= aimedWith then
		aimedWith = id
		if aimOn then
			setAim(false) -- an aim never carries to the next gun
		end
	end
	local mode: "toggle" | "alt" | "none" = "toggle"
	if def and def.noAds then
		mode = if def.altFire then "alt" else "none"
	end
	if mode ~= aimMode then
		if aimOn then
			setAim(false)
		end
		aimMode = mode
	end
	local b = TouchHud.find("AimButton")
	if b then
		b.Visible = mode ~= "none"
	end
end

-- Auto Sprint (Settings, default on): the run is automatic, so there's no
-- Sprint button and no stick lock.
local function applySprintSetting()
	local b = TouchHud.find("SprintButton")
	if b then
		b.Visible = not autoSprint
	end
	if lock then
		lock.Visible = not autoSprint
	end
	if autoSprint and sprintOn then
		setSprint(false)
	end
end

-- Settings (published by the lobby's SettingsService, also in match servers):
-- Auto Sprint and the touch layout.
local function refreshSprintSetting()
	local screen = gui
	local values = PlayerSettings.read(player, 5)
	if not screen or screen ~= gui then
		return
	end
	settingsValues = values
	local v = values and values.autoSprint
	autoSprint = if typeof(v) == "boolean" then v else true
	applySprintSetting()
end

-- Layout ------------------------------------------------------------------------

-- The device layout and the player's saved one (Settings → TOUCH, the
-- layout editor): Shared/TouchLayout, shared with the editor. HUD rules
-- that hide buttons (Auto Sprint, no-ADS guns, empty slots) run after it.
local function layout()
	local r = root
	if not r then
		return
	end
	TouchLayout.refresh(r, settingsValues)
	if not lobbyOnly then
		refreshAim()
	end
	applySprintSetting()
	for name in toggled do
		paint(name)
	end
end

-- Hidden in the vote / draft / replay / match end, and while you're down or
-- spectating (like RIVALS: the death and spectate screens own the bottom).
local function visible(): boolean
	-- A full-screen menu is open over the game (the Settings menu, or any lobby menu in the range:
	-- LoadoutController): the controls go so nothing under the menu takes a tap (owner 2026-11-26).
	if player:GetAttribute("GameSettingsOpen") == true then
		return false
	end
	if lobbyOnly then
		for _, cover in LOBBY_COVERS do
			if player:GetAttribute(cover) == true then
				return false
			end
		end
		return alive()
	end
	local phase = MatchState.phase()
	return not (phase and HIDDEN_PHASES[phase]) and alive()
end

-- Settings DOUBLE TAP TO FIRE: the touch holding Fire (the second of two
-- quick taps on the empty right half), and when the last such tap began.
local tapFire: InputObject? = nil
local lastTapAt = -math.huge

local function endTapFire()
	if tapFire then
		tapFire = nil
		-- (the FIRE button may still be held by another finger)
		local firing = false
		for _, name in touching do
			firing = firing or name == "FireButton"
		end
		if not firing then
			setAction("Fire", false)
		end
	end
end

local function releaseAll()
	for input, name in touching do
		touching[input] = nil
		up(name)
	end
	if ModController then
		ModController.setSmartCancelHover(false)
	end
	endTapFire()
end

local function releaseMovement()
	releaseAll()
	resetToggles()
	releaseStick()
	moveVector = Vector2.zero
	wasMoving = false
	standSince = nil
	if lobbyOnly then
		MovementController.setLobbyTouchMove(Vector2.zero)
	else
		MovementSim.setOwnPush(1)
	end
	local body = player.Character
	if body and body.Parent and body:FindFirstChildOfClass("Humanoid") then
		player:Move(Vector3.zero, true)
	end
end

-- Settings CAMERA THROUGH BUTTONS (default on): Fire, Aim and the Mods
-- (Config/TouchControls CAMERA_THROUGH) let a swipe that starts on them turn
-- the camera; every other button, and all of them with the setting off, take
-- their touch (an interactable button sinks it, so Roblox's camera skips it).
local function applyCameraThrough()
	local through = SettingsApply.get("touchCameraThrough") ~= false
	for d in isButton do
		if d:IsA("GuiButton") then
			local pass = through and TouchControls.CAMERA_THROUGH[d.Name] == true
			d.Interactable = not pass
			d.Active = not pass
			d.AutoButtonColor = false
			for _, child in d:GetDescendants() do
				if child:IsA("GuiObject") and not isButton[child] then
					child.Active = false
				end
			end
		end
	end
end

local function refresh()
	local g = gui
	if not g then
		return
	end
	local touchEnabled = TouchHud.enabled()
	local on = touchEnabled and visible()
	if g.Enabled ~= on then
		g.Enabled = on
		if on then
			if not lobbyOnly then
				TouchHud.refresh()
			end
			layout() -- sizes are real now that the screen draws
			releaseStick()
		else
			releaseMovement()
		end
	end
	if lobbyOnly then
		CoreUi.setLobbyTouch(touchEnabled)
		MovementController.setLobbyTouchMove(if touchEnabled then moveVector else nil)
	elseif on then
		pcall(function()
			GuiService.TouchControlsEnabled = false
		end)
	end
end

function TouchController.stop()
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	local g = gui
	local wasTouch = g ~= nil and g.Enabled
	if wasTouch then
		releaseMovement()
	end
	if lobbyOnly then
		MovementController.setLobbyTouchMove(nil)
		CoreUi.setLobbyTouch(false)
		if g then
			g:Destroy()
		end
	end
	gui, root, stick, nub, lock = nil, nil, nil, nil, nil
	InputController.clearTouchButtons(wasTouch)
end

local function trimLobbyControls(parent: Instance, keep: { [string]: boolean })
	for _, child in parent:GetChildren() do
		if child:IsA("GuiObject") then
			local subtree = LOBBY_CONTENT[child.Name]
			if not keep[child.Name] then
				child:Destroy()
			elseif subtree then
				trimLobbyControls(child, subtree)
			end
		end
	end
end

function TouchController.start()
	local g = TouchHud.screen()
	if not g and not lobbyOnly then
		local pg = player:WaitForChild("PlayerGui")
		local found = pg:WaitForChild("Touch", 10)
		g = if found and found:IsA("ScreenGui") then found else nil
	end
	if not g then
		return
	end
	gui = g
	local r = g:FindFirstChild("Root")
	root = if r and r:IsA("Frame") then r else nil
	if lobbyOnly and root then
		trimLobbyControls(root, LOBBY_CONTENT.Root)
	end
	local s = TouchHud.find("Stick")
	stick = if s and s:IsA("Frame") then s else nil
	local n = s and s:FindFirstChild("Nub")
	nub = if n and n:IsA("Frame") then n else nil
	local l = s and s:FindFirstChild("SprintLock")
	lock = if l and l:IsA("ImageLabel") then l else nil

	-- The buttons let touches through to the camera; we hit-test them here.
	-- Not gated on gameProcessed: a phone can flag a touch over our
	-- (non-interactable) buttons as processed, which made taps miss.
	for _, d in g:GetDescendants() do
		if d:IsA("GuiButton") and d.Name ~= "StickZone" then
			d.Interactable = false
			isButton[d] = true
			if SLOP_BUTTONS[d.Name] then
				table.insert(slopList, d)
			end
		end
	end
	applyCameraThrough()
	connect(SettingsApply.changed, applyCameraThrough)
	connect(UserInputService.InputBegan, function(input: InputObject, processed: boolean)
		local gg = gui
		if not gg or not gg.Enabled or not isPointer(input) or touching[input] then
			return
		end
		local b = hitFor(input)
		if b then
			touching[input] = b.Name
			down(b.Name)
			return
		end
		-- DOUBLE TAP TO FIRE: empty screen, right half, a menu didn't take it
		local cam = Workspace.CurrentCamera
		if
			lobbyOnly
			or processed
			or input.UserInputType ~= Enum.UserInputType.Touch
			or SettingsApply.get("touchDoubleTap") ~= true
			or not cam
			or input.Position.X < cam.ViewportSize.X / 2
			or tapFire
		then
			return
		end
		local now = os.clock()
		local window = SettingsApply.get("touchDoubleTapWindow")
		if now - lastTapAt <= (if typeof(window) == "number" then window else 0.25) then
			lastTapAt = -math.huge
			tapFire = input
			setAction("Fire", true)
		else
			lastTapAt = now
		end
	end)
	connect(UserInputService.InputEnded, function(input: InputObject)
		local name = touching[input]
		if name then
			touching[input] = nil
			local modSlot = MOD_SLOT[name]
			if
				modSlot
				and ModController
				and ModHudController
				and ModController.isSmartTouchActive()
			then
				ModController.setSmartCancelHover(ModHudController.cancelHitTest(guiPoint(input)))
			end
			up(name)
			if modSlot and ModController then
				ModController.onTouchModReleased(modSlot)
			end
		end
		if input == tapFire then
			endTapFire()
		end
		if input == stickInput then
			releaseStick()
		end
	end)

	-- A touch can end without an InputEnded (a notification pulled down, the
	-- app sent to the background): let go of everything so nothing sticks.
	connect(UserInputService.WindowFocusReleased, function()
		if lobbyOnly and gui and gui.Enabled then
			releaseMovement()
			return
		end
		releaseAll()
		if stickInput then
			releaseStick()
		end
	end)

	-- The stick: touches that start in the zone (a button, so the camera skips them).
	local zone = TouchHud.find("StickZone")
	if zone then
		connect(zone.InputBegan, function(input: InputObject)
			-- A tap on a button inside the zone (Sprint) is that button's, not the stick's.
			if
				not gui
				or not gui.Enabled
				or stickInput
				or not isPointer(input)
				or hitFor(input)
			then
				return
			end
			stickInput = input
			origin = guiPoint(input)
			placeStick(origin, false)
		end)
	end
	connect(UserInputService.InputChanged, function(input: InputObject)
		local name = touching[input]
		if
			not lobbyOnly
			and not name
			and RunService:IsStudio()
			and input.UserInputType == Enum.UserInputType.MouseMovement
		then
			for heldInput, heldName in touching do
				if
					heldInput.UserInputType == Enum.UserInputType.MouseButton1
					and MOD_SLOT[heldName]
				then
					name = heldName
					break
				end
			end
		end
		if
			name
			and MOD_SLOT[name]
			and ModController
			and ModHudController
			and ModController.isSmartTouchActive()
		then
			ModController.setSmartCancelHover(ModHudController.cancelHitTest(guiPoint(input)))
		end
		local held = stickInput
		if not held then
			return
		end
		if
			input == held
			or (
				held.UserInputType == Enum.UserInputType.MouseButton1
				and input.UserInputType == Enum.UserInputType.MouseMovement
			)
		then
			dragStick(guiPoint(input))
		end
	end)

	-- No match settings screen yet: Settings stays hidden.
	local settingsButton = TouchHud.find("SettingsButton")
	if settingsButton then
		settingsButton.Visible = false
	end
	local scoreboardButton = TouchHud.find("ScoreboardButton")
	if scoreboardButton then
		scoreboardButton.Visible = true
		local _, icon = faceOf("ScoreboardButton")
		if icon and ArenaState.on() then
			ArenaArt.replace(icon, "Scoreboard")
		end
	end

	if not lobbyOnly then
		TouchHud.onLoadout(refreshAim)
		refreshAim()
	end
	task.spawn(function()
		refreshSprintSetting()
		if gui ~= g then
			return
		end
		local values = player:FindFirstChild("Settings")
		if values and values:IsA("StringValue") then
			connect(values.Changed, function()
				refreshSprintSetting()
				layout()
			end)
		end
		layout()
	end)

	RunService:BindToRenderStep("TouchControls", Enum.RenderPriority.Input.Value + 1, step)
	connect(player.CharacterAdded, function()
		releaseAll()
		resetToggles()
		if lobbyOnly then
			releaseStick()
		end
	end)
	if lobbyOnly then
		for _, cover in LOBBY_COVERS do
			connect(player:GetAttributeChangedSignal(cover), refresh)
		end
	else
		pcall(function() -- the range has no match state
			connect(MatchState.changed("Phase"), refresh)
		end)
	end
	connect(InputMode.changed, refresh) -- a real input change or FORCE CONTROLS
	connect(player:GetAttributeChangedSignal("GameSettingsOpen"), refresh)
	if RunService:IsStudio() then
		connect(Workspace:GetAttributeChangedSignal("ForceTouchUI"), refresh)
	end
	local camera = Workspace.CurrentCamera
	if camera then
		connect(camera:GetPropertyChangedSignal("ViewportSize"), layout)
	end
	connect(GuiService:GetPropertyChangedSignal("TopbarInset"), layout)
	refreshVisible = refresh
	refresh()
	task.defer(function()
		layout()
		releaseStick()
	end)
end

return TouchController
