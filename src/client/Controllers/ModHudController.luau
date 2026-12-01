--!strict
-- Feeds the Mod UI (Mods.md → Controls) from ModController each frame. The
-- screens themselves are Studio-built: the bottom HUD's Mod cells on desktop
-- (Util/BottomHud), the touch screen's Mod buttons and alt button on touch
-- (Util/TouchHud), and the held hint ("LMB Throw · RMB Lob · E Cancel") on the
-- status tray (Util/StatusTray). Also plays the ready sound when a Mod comes
-- back. A charged Mod (Recon) still shows a code-built charge meter under the
-- crosshair (no Studio screen yet): power fill with ticks and the picked
-- bounces. GUI properties are only written when they change.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LessonConfig = require(ReplicatedStorage.Shared.Config.Lesson)
local StateValues = require(ReplicatedStorage.Shared.StateValues)
local MatchState = require(ReplicatedStorage.Shared.MatchState)

local Config = require(ReplicatedStorage.Shared.Config.Mods)

local BottomHud = require(script.Parent.Parent.Util.BottomHud)
local Watched = require(script.Parent.Parent.Util.Watched)
local Charges = require(ReplicatedStorage.Shared.Mods.Charges)
local Mods = require(ReplicatedStorage.Shared.Mods)
local StatusTray = require(script.Parent.Parent.Util.StatusTray)
local ModAudio = require(script.Parent.Parent.Util.ModAudio)
local TouchHud = require(script.Parent.Parent.Util.TouchHud)
local ModController = require(script.Parent.ModController)
local ArenaArt = require(script.Parent.Parent.Util.ArenaArt)
local ArenaConfig = require(ReplicatedStorage.Shared.Config.Arena)
local ArenaRules = require(ReplicatedStorage.Shared.ArenaRules)
local ArenaState = require(script.Parent.Parent.Util.ArenaState)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local Ui = require(script.Parent.Parent.Util.Ui)

local ModHudController = {}

local player = Players.LocalPlayer

local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)
local MUTED = Color3.fromHex("CCCCCF")
local BACK = Theme.COLORS.panel
local CYAN = Config.COLORS.ally
local GOLD = Color3.fromHex("FFC83D")
local HEAVY = Font.new("rbxassetid://12187365977", Enum.FontWeight.Heavy)

-- Per-slot state: the change-detection keys and the touch Mod button.
type SlotState = {
	wasCooling: boolean, -- for the ready sound when a charge comes back
	activeTotal: number, -- effect running (a zone, a heal): its full length
	activeUntil: number,
	deniedAt: number,
	-- Touch Mod button (nil off touch).
	button: GuiButton?,
	buttonText: TextLabel?,
	shownTouch: string,
	nudgeScale: UIScale?, -- the touch button's nudge pulse
	info: BottomHud.ModInfo?, -- reused every frame for BottomHud.setMod (no table per slot per frame)
}

-- The charge meter (Recon).
type Meter = {
	group: CanvasGroup,
	fill: Frame,
	gradient: UIGradient,
	percent: TextLabel,
	pips: { Frame },
	shown: number, -- the fill drawn (eased toward the charge)
	alpha: number, -- group fade 0 (shown) .. 1
	bounces: number, -- the count last shown, and when it changed (the pips pop)
	popAt: number,
	fullAt: number, -- when the charge reached full (one flash, then held)
}
local meter: Meter? = nil
local METER_WIDTH = 240
local METER_MAX_PIPS = 3
local DANGER = Color3.fromHex("FF4D5E")
local DANGER_STROKE = Color3.fromHex("FF9AA5")
local cancelZone: { frame: Frame, stroke: UIStroke, scale: UIScale }? = nil
local altButton: GuiButton? = nil
local slots: { SlotState } = {}
local started = false

local make = Ui.make

local function text(props: { [string]: any }, parent: Instance): TextLabel
	props.BackgroundTransparency = 1
	props.TextColor3 = props.TextColor3 or WHITE
	local label = make("TextLabel", props, parent)
	make("UIStroke", { Color = BLACK, Thickness = 1.5, Transparency = 0.55 }, label)
	return label
end

local function buildCancelZone(screen: ScreenGui)
	local frame = make("Frame", {
		Name = "ModCancelZone",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.8),
		Size = UDim2.fromOffset(108, 42),
		BackgroundColor3 = BACK,
		BackgroundTransparency = 0.22,
		BorderSizePixel = 0,
		Visible = false,
	}, screen)
	make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, frame)
	local stroke =
		make("UIStroke", { Color = WHITE, Thickness = 1.5, Transparency = 0.45 }, frame) :: UIStroke
	local scale = make("UIScale", { Scale = 1 }, frame) :: UIScale
	text({
		Name = "Label",
		Position = UDim2.fromScale(0, 0),
		Size = UDim2.fromScale(1, 1),
		FontFace = HEAVY,
		TextSize = 13,
		Text = "✕  CANCEL",
	}, frame)
	cancelZone = { frame = frame, stroke = stroke, scale = scale }
end

function ModHudController.cancelHitTest(screenPoint: Vector2): boolean
	local cz = cancelZone
	if not cz or not cz.frame.Visible then
		return false
	end
	local pad = 20
	local pos = cz.frame.AbsolutePosition
	local size = cz.frame.AbsoluteSize
	return screenPoint.X >= pos.X - pad
		and screenPoint.X <= pos.X + size.X + pad
		and screenPoint.Y >= pos.Y - pad
		and screenPoint.Y <= pos.Y + size.Y + pad
end

-- Charge meter: under the crosshair, faded in while a charged Mod is up.
local function buildMeter()
	local screen = make("ScreenGui", {
		Name = "ChargeMeter",
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 2,
	}, player:WaitForChild("PlayerGui"))
	local group = make("CanvasGroup", {
		Name = "Meter",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.5, 58),
		Size = UDim2.fromOffset(METER_WIDTH + 80, 58),
		BackgroundTransparency = 1,
		GroupTransparency = 1,
		Visible = false,
	}, screen)
	text({
		Name = "Label",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 40, 0, 14),
		Size = UDim2.fromOffset(100, 14),
		FontFace = HEAVY,
		TextSize = 12,
		TextColor3 = MUTED,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "POWER",
	}, group)
	local percent = text({
		Name = "Percent",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(0, 40 + METER_WIDTH, 0, 14),
		Size = UDim2.fromOffset(80, 14),
		FontFace = HEAVY,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "0%",
	}, group)
	local track = make("Frame", {
		Name = "Track",
		Position = UDim2.fromOffset(40, 18),
		Size = UDim2.fromOffset(METER_WIDTH, 8),
		BackgroundColor3 = BACK,
		BackgroundTransparency = 0.3,
		BorderSizePixel = 0,
	}, group)
	make("UICorner", { CornerRadius = UDim.new(0, 3) }, track)
	make("UIStroke", { Color = WHITE, Thickness = 1, Transparency = 0.55 }, track)
	local fill = make("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = WHITE,
		BorderSizePixel = 0,
	}, track)
	make("UICorner", { CornerRadius = UDim.new(0, 3) }, fill)
	local gradient = make("UIGradient", {
		Color = ColorSequence.new(CYAN:Lerp(BLACK, 0.25), CYAN:Lerp(WHITE, 0.35)),
	}, fill)
	for _, at in { 0.25, 0.5, 0.75 } do
		make("Frame", {
			Name = "Tick",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(at, 0, 0, 0),
			Size = UDim2.new(0, 2, 1, 0),
			BackgroundColor3 = BLACK,
			BackgroundTransparency = 0.45,
			BorderSizePixel = 0,
			ZIndex = 2,
		}, track)
	end
	text({
		Name = "BouncesLabel",
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.fromOffset(40, 34),
		Size = UDim2.fromOffset(80, 14),
		FontFace = HEAVY,
		TextSize = 12,
		TextColor3 = MUTED,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "BOUNCES",
	}, group)
	local pips = {}
	for i = 1, METER_MAX_PIPS do
		local pip = make("Frame", {
			Name = "Bounce" .. i,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(40 + 80 + (i - 1) * 20, 41),
			Size = UDim2.fromOffset(9, 9),
			Rotation = 45,
			BackgroundColor3 = CYAN,
			BorderSizePixel = 0,
		}, group)
		make("UIStroke", { Color = WHITE, Thickness = 1, Transparency = 0.4 }, pip)
		pips[i] = pip
	end
	meter = {
		group = group,
		fill = fill,
		gradient = gradient,
		percent = percent,
		pips = pips,
		shown = 0,
		alpha = 1,
		bounces = 0,
		popAt = -math.huge,
		fullAt = -math.huge,
	}
	buildCancelZone(screen)
end

local function build()
	buildMeter()
	for i = 1, Config.SLOTS do
		slots[i] = {
			wasCooling = false,
			activeTotal = 0,
			activeUntil = 0,
			deniedAt = -math.huge,
			button = nil,
			buttonText = nil,
			shownTouch = "",
		}
	end

	-- Touch: the Studio-built Mod buttons on the touch screen (UI.Match.Touch,
	-- Util/TouchHud). TouchController links them to the Mod1/2/3 actions; here
	-- they get their icon, cooldown seconds and held state.
	for i = 1, Config.SLOTS do
		local b = TouchHud.find("Mod" .. i .. "Button")
		local label = b and b:FindFirstChild("Label", true)
		if b and b:IsA("GuiButton") and label and label:IsA("TextLabel") then
			slots[i].button = b
			slots[i].buttonText = label
		end
	end
	local alt = TouchHud.find("ModAltButton")
	if alt and alt:IsA("GuiButton") then
		-- Its press is TouchController's (its own hit-test, on touch down);
		-- an Activated hook here as well fired the alt twice.
		alt.Visible = false
		altButton = alt
	end
end

-- First-time power nudge (vault/01 Design/First Ten Minutes.md): in a new player's first matches
-- (MatchState "OnboardingMatch"), a power that hasn't been used yet this match pulses in a live round until its
-- first use. Not saved: it only runs in those two matches.
local usedIds: { [string]: boolean } = {}
local usedMatch = ""

local function nudges(view: ModController.SlotView, slot: number): boolean
	local id = view.id
	if id == nil then
		return false
	end
	local onboarding = MatchState.get("OnboardingMatch")
	local round = MatchState.get("Round")
	local key = `{tostring(onboarding)}`
	if key ~= usedMatch or round == 1 and MatchState.phase() == "Countdown" then
		usedMatch = key
		table.clear(usedIds)
	end
	if view.charges < view.max or view.held then
		usedIds[id] = true
	end
	if MatchState.get("Mode") == LessonConfig.MODE then
		-- the practice lane: this step's power pulses whenever there is one to use
		local lesson = MatchState.get("Lesson")
		return view.charges > 0
			and not view.held
			and MatchState.phase() == "Live"
			and typeof(lesson) == "table"
			and (lesson :: any).slot == slot
			and (lesson :: any).hint ~= "won"
	end
	if typeof(onboarding) ~= "number" or onboarding < 1 or usedIds[id] then
		return false
	end
	local phase = MatchState.phase()
	return phase == "Live" or phase == "SuddenDeath"
end

-- Touch: the same small skull on the power's button (Util/BottomHud draws the desktop one).
local function touchSkull(button: Instance, on: boolean)
	local skull = button:FindFirstChild("KillSkull")
	if not skull and on then
		local made = Instance.new("ImageLabel")
		made.Name = "KillSkull"
		made.AnchorPoint = Vector2.new(0.5, 1)
		made.Position = UDim2.fromScale(0.5, 0.94)
		made.Size = UDim2.fromScale(0.3, 0.3)
		made.BackgroundTransparency = 1
		made.ScaleType = Enum.ScaleType.Fit
		made.Image = ArenaArt.id("Skull")
		made.ZIndex = 12
		made.Parent = button
		skull = made
	end
	if skull and skull:IsA("ImageLabel") then
		skull.Visible = on
	end
end

local function writeSlot(ui: SlotState, view: ModController.SlotView, slot: number, now: number)
	local id = view.id
	local nudge = nudges(view, slot)
	local key = ModController.keyLabel(slot)

	-- Out of charges: a recharging Mod sweeps and counts down; a per-round
	-- one just stays dimmed until the next refill.
	local cooling = id ~= nil
		and view.charges < 1
		and StateValues.get(player, "ModUnlimitedCharges") ~= true
	local recharging = cooling and view.cooldown > 0
	local share = if recharging then view.remaining / view.cooldown else 0
	local secs = ""
	if recharging then
		secs = if view.remaining >= 1
			then tostring(math.ceil(view.remaining))
			else string.format("%.1f", view.remaining)
	end
	-- The arena: a used-up power that doesn't recharge by itself comes back for kills (server: ArenaService).
	local killsLeft: number? = nil
	local need = if cooling
			and id ~= nil
			and ArenaState.on()
		then ArenaRules.killsFor(id, view.level, view.cooldown, ArenaConfig.POWER_KILLS :: any)
		else nil
	if need then
		local done = StateValues.get(player, "ArenaPower" .. slot)
		local left = math.max(need - (if typeof(done) == "number" then done else 0), 1)
		killsLeft = left
		share = left / need
		secs = tostring(left)
	end
	if ui.wasCooling and not cooling and id ~= nil then
		ModAudio.play(ModAudio.SOUNDS.Ready)
	end
	ui.wasCooling = cooling

	local private = ModController.privateState()
	local activeUntil = private and StateValues.get(private, "Mod" .. slot .. "ActiveUntil")
	local serverNow = workspace:GetServerTimeNow()
	if typeof(activeUntil) == "number" and activeUntil ~= ui.activeUntil then
		ui.activeUntil = activeUntil
		ui.activeTotal = math.max(activeUntil - serverNow, 0.01)
	end
	local activeLeft = if typeof(activeUntil) == "number" then activeUntil - serverNow else 0

	-- The Studio-built bottom HUD (desktop) shows the slot; touch uses the
	-- touch screen's Mod buttons below.
	if not TouchHud.active() and BottomHud.active() then
		local info = ui.info
		if not info then
			info = {} :: any
			ui.info = info
		end
		local i = info :: BottomHud.ModInfo
		i.id = id
		i.icon = if view.def then view.def.icon or "" else ""
		i.role = if view.def then view.def.role else nil
		i.level = view.level
		i.key = key
		i.cooling = cooling
		i.share = share
		i.seconds = secs
		i.kills = killsLeft
		i.charges = view.charges
		i.max = view.max
		i.held = view.held
		i.denied = now - ui.deniedAt
		i.active = if activeLeft > 0 then activeLeft / ui.activeTotal else 0
		i.nudge = nudge
		BottomHud.setMod(slot, i)
	end
	-- Touch: the nudged button breathes (its own UIScale, so it never fights the press scale).
	local tb = ui.button
	if tb then
		local scale = ui.nudgeScale
		if not scale then
			local made = Instance.new("UIScale")
			made.Name = "Nudge"
			made.Parent = tb
			ui.nudgeScale = made
			scale = made
		end
		local s = scale :: UIScale
		s.Scale = if nudge and not cooling then 1 + 0.1 * (0.5 + 0.5 * math.sin(now * 5)) else 1
	end

	-- Touch button: written only when something it shows changed.
	local button, label = ui.button, ui.buttonText
	local touchKey = string.format(
		"%s|%s|%s|%s|%s|%s",
		tostring(killsLeft),
		tostring(id),
		secs,
		tostring(cooling),
		tostring(view.held),
		tostring(nudge)
	)
	if button and label and touchKey ~= ui.shownTouch then
		ui.shownTouch = touchKey
		button.Visible = id ~= nil
		local icon = button:FindFirstChild("Icon", true)
		local iconId = if view.def then view.def.icon else ""
		if icon and icon:IsA("ImageLabel") then
			icon.Image = iconId
			icon.ImageTransparency = if cooling then 0.7 else 0
		end
		local glyph = if view.def and iconId == "" then view.def.glyph else ""
		label.Text = if cooling then secs else glyph
		touchSkull(button, killsLeft ~= nil)
		local stroke = button:FindFirstChildOfClass("UIStroke")
		if stroke then
			-- nudge: a gold ring ("gold = act now", UI Theme v4 rings) until the power is first used
			stroke.Color = if nudge and not view.held then GOLD elseif view.held then CYAN else WHITE
			stroke.Transparency = if view.held or nudge then 0 else 0.6
		end
	end
end

-- The charge meter: fades in with a charged Mod up, the fill eases to the
-- charge, flashes white at full; the pips show the picked bounces.
local function updateMeter(dt: number, now: number)
	local m = meter
	if not m then
		return
	end
	local state = ModController.chargeState()
	m.alpha = math.clamp(m.alpha + (if state then -dt / 0.12 else dt / 0.2), 0, 1)
	m.group.GroupTransparency = m.alpha
	m.group.Visible = m.alpha < 1
	if not state then
		return
	end
	local k = 1 - math.exp(-30 * dt)
	m.shown += (state.charge - m.shown) * k
	if not state.charging then
		m.shown = 0
	end
	m.fill.Size = UDim2.fromScale(m.shown, 1)
	local full = state.charge >= 1
	-- At full: one plain-white flash (the gradient off), then held cyan.
	if full and m.fullAt == -math.huge then
		m.fullAt = now
	elseif not full then
		m.fullAt = -math.huge
	end
	m.gradient.Enabled = not (full and now - m.fullAt < 0.12)
	m.percent.Text = if full then "MAX" else string.format("%d%%", math.floor(state.charge * 100))
	m.percent.TextColor3 = if full then CYAN else WHITE
	-- A new bounce count: the pips pop (Quint out, no overshoot).
	if state.bounces ~= m.bounces then
		m.bounces = state.bounces
		m.popAt = now
	end
	local pop = 1 - math.clamp((now - m.popAt) / 0.18, 0, 1)
	local size = 9 + 5 * pop ^ 5
	for i, pip in m.pips do
		pip.Visible = i <= state.maxBounces
		local on = i <= state.bounces
		pip.BackgroundColor3 = if on then CYAN else BACK
		pip.BackgroundTransparency = if on then 0 else 0.3
		pip.Size = UDim2.fromOffset(size, size)
	end
end

-- While you spectate: the watched fighter's slot, from their public kit
-- (`Mod<n>Id` / `Level`, `ModHeld`) and the charges the server sent only to
-- their spectators (Util/Watched, SpectateFeed "Mods").
local function subjectView(slot: number): ModController.SlotView?
	local holder = Watched.get()
	if not holder then
		return nil
	end
	local row = Watched.modRow(slot)
	local p = "Mod" .. slot
	local idValue = if row then row.id else StateValues.get(holder, p .. "Id")
	local levelValue = if row then row.level else StateValues.get(holder, p .. "Level")
	local level = if typeof(levelValue) == "string" then levelValue else "L1"
	local view: ModController.SlotView = {
		id = nil,
		level = level,
		def = nil,
		stats = nil,
		charges = 0,
		max = 0,
		remaining = 0,
		cooldown = 0,
		held = false,
		built = false,
	}
	if typeof(idValue) ~= "string" then
		return view
	end
	local def = Mods.def(idValue)
	local stats = Mods.stats(idValue, level)
	if not def or not stats then
		return view
	end
	view.id, view.def, view.stats = idValue, def, stats
	view.max, view.cooldown, view.built = stats.charges, stats.cooldown, Mods.isBuilt(idValue)
	view.held = StateValues.get(holder, "ModHeld") == slot
	local charges = if row then row.charges else stats.charges
	local rechargeAt = if row then row.rechargeAt else nil
	if rechargeAt then
		local now = workspace:GetServerTimeNow()
		charges, rechargeAt =
			Charges.settle(charges, rechargeAt, stats.charges, stats.cooldown, now)
		view.remaining = Charges.remaining(charges, rechargeAt, stats.charges, stats.cooldown, now)
	end
	view.charges = charges
	return view
end

local function update(dt: number)
	if not started then
		return
	end
	local now = os.clock()
	updateMeter(dt, now)
	local any = false
	local watching = BottomHud.isSpectating()
	for slot, ui in slots do
		local view = (if watching then subjectView(slot) else nil) or ModController.slot(slot)
		any = any or view.id ~= nil
		writeSlot(ui, view, slot, now)
	end
	-- Yours, or the watched fighter's while you spectate.
	BottomHud.setModsVisible(any)

	-- The held hint sits on its plate over the status tray (no-op until bound).
	local message, warning = ModController.hint()
	StatusTray.setHint(message or "", warning == true)

	local alt = altButton
	if alt then
		local held = ModController.heldSlot()
		local view = if held ~= 0 then ModController.slot(held) else nil
		local altHint = view and view.def and view.def.hint.alt
		alt.Visible = altHint ~= nil
		local label = alt:FindFirstChild("Label", true)
		if label and label:IsA("TextLabel") and altHint and view and view.def then
			local charge = if view.def.activation == "HeldCharge"
				then ModController.chargeState()
				else nil
			label.Text = if charge
				then string.format("BOUNCE %d", charge.bounces)
				else string.upper(altHint)
		end
	end
	local cz = cancelZone
	if cz then
		local active = ModController.isSmartTouchActive()
		cz.frame.Visible = active
		if active then
			local hover = ModController.isSmartCancelHover()
			cz.frame.BackgroundColor3 = if hover then DANGER else BACK
			cz.frame.BackgroundTransparency = if hover then 0.08 else 0.22
			cz.stroke.Color = if hover then DANGER_STROKE else WHITE
			cz.stroke.Transparency = if hover then 0.1 else 0.45
			cz.scale.Scale = if hover then 1.12 else 1
		else
			cz.scale.Scale = 1
		end
	end
end

function ModHudController.start()
	build()
	started = true
	StatusTray.start()
	-- A denied use: the bottom HUD's Mod cell flashes red and shakes.
	ModController.onDeny(function(slot: number, _reason: string)
		local ui = slots[slot]
		if ui then
			ui.deniedAt = os.clock()
		end
	end)
	RunService.RenderStepped:Connect(update)
end

return ModHudController
