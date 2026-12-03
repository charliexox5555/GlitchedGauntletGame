--!strict
-- The one place each client applies the player's saved settings
-- (vault/02 Art/UI Settings.md → Wiring the settings; numbers in
-- Config/SettingsApply). The lobby client starts it in lobby servers, the
-- match client in match servers (start() is safe to call twice). It reads the
-- server-published "Settings" StringValue (Shared/PlayerSettings) and:
--   * applies the world-wide rows itself: optimized lighting and textures,
--     hide HUD / side tasks (named ScreenGuis), the lobby camera's sensitivity
--     and FOV, the volume sliders (SoundGroups) and UI SOUNDS;
--   * answers the rest for the systems that own them: get(id), onChanged(fn),
--     lowVfx() / vfxCount(n), scaleTurn() (CameraController), palette() and
--     hitColors() (colourblind + damage highlight).
-- The lobby SettingsController previews edits at once with preview(values);
-- the server's publish then confirms them.

local Lighting = game:GetService("Lighting")
local MaterialService = game:GetService("MaterialService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"):WaitForChild("SettingsApply") :: ModuleScript)
local HealthLog = require(Shared:WaitForChild("HealthLog") :: ModuleScript)
local Settings = require(Shared:WaitForChild("Config"):WaitForChild("Settings") :: ModuleScript)
local PlayerSettings = require(Shared:WaitForChild("PlayerSettings") :: ModuleScript)
local UiSfx = require(Shared:WaitForChild("UiSfx") :: ModuleScript)
local InputMode = require(Shared:WaitForChild("InputMode") :: ModuleScript)
local Audio = require(Shared:WaitForChild("Config"):WaitForChild("Audio") :: ModuleScript)
local CameraConfig = require(Shared:WaitForChild("Config"):WaitForChild("Camera") :: ModuleScript)

type Values = PlayerSettings.Values
export type TurnMode = "hip" | "aim" | "scope"

local SettingsApply = {}

local player = Players.LocalPlayer
local values: Values = PlayerSettings.defaults()
local changedEvent = Instance.new("BindableEvent")
-- Connections made through onChanged belong to the script that made them, so a
-- destroyed match-client copy drops its own (a BindableEvent, not a Lua list).
SettingsApply.changed = changedEvent.Event
local started = false

-- The whole table of values (cleaned; read only).
function SettingsApply.values(): Values
	return values
end

function SettingsApply.get(id: string): any
	local v = values[id]
	if v == nil then
		return PlayerSettings.default(id)
	end
	return v
end

local function on(id: string): boolean
	return SettingsApply.get(id) == true
end

local function num(id: string): number
	local v = SettingsApply.get(id)
	return if typeof(v) == "number" then v else 0
end

-- KEYBINDS ---------------------------------------------------------------------------

local function keysOf(id: string): { string }
	local v = SettingsApply.get(id)
	return if typeof(v) == "table" then v :: { string } else {}
end

-- `key` is one of the saved keys of keybind row `id` (keyboard, alt, controller).
function SettingsApply.keyIs(id: string, key: Enum.KeyCode): boolean
	return table.find(keysOf(id), key.Name) ~= nil
end

-- The row's keys differ from its default (a player rebound it).
local function rebound(id: string): boolean
	local have, base = keysOf(id), PlayerSettings.default(id) :: { string }
	for i = 1, 3 do
		if (have[i] or "") ~= (base[i] or "") then
			return true
		end
	end
	return false
end

-- A saved key of row `id` is held (keyboard and alt; `pad`: the controller
-- button too; the movement rows' stick isn't rebindable).
local function anyDown(id: string, pad: boolean?): boolean
	for i = 1, if pad then 3 else 2 do
		local name = keysOf(id)[i]
		if name and name ~= "" then
			local ok, code = pcall(function()
				return (Enum.KeyCode :: any)[name]
			end)
			if ok and code then
				local down = if i == 3
					then UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, code)
					else UserInputService:IsKeyDown(code)
				if down then
					return true
				end
			end
		end
	end
	return false
end

local movesAreRebound = false
local MOVE_ROWS = { "kForward", "kBack", "kLeft", "kRight" }
local function movesRebound(): boolean
	for _, id in MOVE_ROWS do
		if rebound(id) then
			return true
		end
	end
	return false
end

-- Rebound WALK / STRAFE keys (keyboard): the move from the saved keys, after
-- Roblox's control module (which still reads WASD) each frame.
local function keyboardMove(humanoid: Humanoid)
	if InputMode.preferred() ~= Enum.PreferredInput.KeyboardAndMouse or not movesAreRebound then
		return
	end
	if UserInputService:GetFocusedTextBox() then
		return
	end
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local f = (if anyDown("kForward") then 1 else 0) - (if anyDown("kBack") then 1 else 0)
	local r = (if anyDown("kRight") then 1 else 0) - (if anyDown("kLeft") then 1 else 0)
	local look = cam.CFrame.LookVector * Vector3.new(1, 0, 1)
	local right = cam.CFrame.RightVector * Vector3.new(1, 0, 1)
	local dir = Vector3.zero
	if look.Magnitude > 1e-3 then
		dir += look.Unit * f
	end
	if right.Magnitude > 1e-3 then
		dir += right.Unit * r
	end
	humanoid:Move(if dir.Magnitude > 1e-3 then dir.Unit else Vector3.zero, false)
end

-- Rebound JUMP: the saved keys jump; Space / ButtonA are sunk unless still bound.
local JUMP_ACTION = "GGJumpKeys"
local jumpBound = false
local jumpKeys = ""
local function applyJumpKeys()
	local want = rebound("kJump")
	local sig = table.concat(keysOf("kJump"), "|")
	if want == jumpBound and sig == jumpKeys then
		return
	end
	jumpBound, jumpKeys = want, sig
	ContextActionService:UnbindAction(JUMP_ACTION)
	if not want then
		return
	end
	-- Space / A are only taken from Roblox when the player moved JUMP off them
	-- (A also confirms in menus, so it stays untouched otherwise).
	local codes: { Enum.KeyCode } = {}
	for _, default in { Enum.KeyCode.Space, Enum.KeyCode.ButtonA } do
		if not SettingsApply.keyIs("kJump", default) then
			table.insert(codes, default)
		end
	end
	for _, name in keysOf("kJump") do
		local ok, code = pcall(function()
			return (Enum.KeyCode :: any)[name]
		end)
		if ok and code and not table.find(codes, code) then
			table.insert(codes, code)
		end
	end
	ContextActionService:BindActionAtPriority(JUMP_ACTION, function(_, state, input)
		if UserInputService:GetFocusedTextBox() then
			return Enum.ContextActionResult.Pass
		end
		if SettingsApply.keyIs("kJump", input.KeyCode) then
			if state == Enum.UserInputState.Begin then
				local character = player.Character
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")
				if humanoid then
					humanoid.Jump = true
				end
			end
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Sink -- Space / A no longer jump
	end, false, Enum.ContextActionPriority.High.Value, table.unpack(codes))
end

-- `fn` now and after every change.
function SettingsApply.onChanged(fn: () -> ()): RBXScriptConnection
	local c = SettingsApply.changed:Connect(fn)
	task.spawn(fn)
	return c
end

-- VFX ------------------------------------------------------------------------------

-- Automatic quality (below): 0 as set, 1 + OPTIMIZED LIGHTING, 2 + OPTIMIZED VFX, 3 + OPTIMIZED TEXTURES and near
-- signs only (Config LOW_GUI_DISTANCE), on this device until it leaves.
local autoLevel = 0

function SettingsApply.lowVfx(): boolean
	return autoLevel >= 2 or on("optimizedVfx")
end

-- A decorative particle count (dust, chips, embers, smoke) under Optimized VFX.
function SettingsApply.vfxCount(n: number): number
	if not SettingsApply.lowVfx() then
		return n
	end
	return math.floor(n * Config.VFX_EMIT_SCALE)
end

-- CAMERA ---------------------------------------------------------------------------

-- Horizontal and vertical multipliers (sign = inverted) for a turn mode.
function SettingsApply.turnScale(mode: TurnMode): (number, number)
	local base = num("sensitivity") / Config.SENS_NEUTRAL
	if mode == "aim" then
		base *= num("sensAiming") / 100
	elseif mode == "scope" then
		base *= num("sensScoped") / 100
	end
	local x = base * num("sensHorizontal") / 100
	local y = base * num("sensVertical") / 100
	if on("invertX") then
		x = -x
	end
	if on("invertY") then
		y = -y
	end
	return x, y
end

local function yawPitch(look: Vector3): (number, number)
	return math.atan2(-look.X, -look.Z), math.asin(math.clamp(look.Y, -1, 1))
end

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

-- The camera module turned the view from `lastLook` by this frame's input
-- (mouse, stick or touch): rescale that turn by the player's sensitivity.
-- Rotates about Camera.Focus, so a third-person orbit stays on its subject.
-- STICK DEADZONE (controller): the stick sits off centre but inside the
-- player's deadzone (drift), so it shouldn't move anything.
function SettingsApply.stickDrift(stick: Enum.KeyCode): boolean
	if not InputMode.gamepad() then
		return false
	end
	local zone = num("stickDeadzone") / 100
	if zone <= 0 then
		return false
	end
	for _, input in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
		if input.KeyCode == stick then
			local m = Vector2.new(input.Position.X, input.Position.Y).Magnitude
			return m > 0 and m < zone
		end
	end
	return false
end

-- A thumb swipe's own scale (Config TOUCH_LOOK): finer when it is slow (FINE AIM), and by the zoom's view. `turn` =
-- this frame's turn (radians), `zoom` = the aimed view's share of the hip view (1 = not aiming).
local swipeSpeed = 0 -- degrees a second, smoothed
local swipeAt = -math.huge
function SettingsApply.touchScale(turn: number, dt: number, zoom: number): number
	local L = Config.TOUCH_LOOK
	local scale = math.max(zoom, L.zoomMin)
	if on("touchFineAim") and dt > 0 then
		local now = os.clock()
		local speed = math.deg(turn) / dt
		if now - swipeAt > L.rest then
			swipeSpeed = speed
		else
			swipeSpeed += (speed - swipeSpeed) * (1 - math.exp(-dt / L.smooth))
		end
		if turn > Config.TURN_EPSILON then
			swipeAt = now
		end
		local t = math.clamp((swipeSpeed - L.slow) / (L.fast - L.slow), 0, 1)
		scale *= L.fine + (1 - L.fine) * t * t * (3 - 2 * t)
	end
	return scale
end

-- `zoom` and `dt` (the match camera): touch look only (touchScale).
function SettingsApply.scaleTurn(
	cam: Camera,
	lastLook: Vector3,
	mode: TurnMode,
	zoom: number?,
	dt: number?
)
	local sx, sy = SettingsApply.turnScale(mode)
	if SettingsApply.stickDrift(Enum.KeyCode.Thumbstick2) then
		sx, sy = 0, 0 -- a drifting right stick turns nothing
	end
	local touch = zoom ~= nil and dt ~= nil and InputMode.touch()
	if sx == 1 and sy == 1 and not touch then
		return
	end
	local cf = cam.CFrame
	local y0, p0 = yawPitch(lastLook)
	local y1, p1 = yawPitch(cf.LookVector)
	local dy, dp = wrap(y1 - y0), p1 - p0
	if touch then
		local t =
			SettingsApply.touchScale(math.sqrt(dy * dy + dp * dp), dt :: number, zoom :: number)
		if mode == "scope" then
			t *= Config.TOUCH_LOOK.scope
		end
		sx *= t
		sy *= t
	end
	if math.abs(dy) < Config.TURN_EPSILON and math.abs(dp) < Config.TURN_EPSILON then
		return
	end
	if math.abs(dy) > Config.TURN_RESET or math.abs(dp) > Config.TURN_RESET then
		return -- a camera reset (a menu handed it back), not a turn
	end
	local limit = Config.PITCH_LIMIT
	local pitch = math.clamp(p0 + dp * sy, math.min(-limit, p1), math.max(limit, p1))
	local rot = CFrame.fromOrientation(pitch, y0 + dy * sx, 0)
	local pivot = cam.Focus.Position
	local dist = (cf.Position - pivot).Magnitude
	local pos = if dist > Config.ORBIT_MIN then pivot - rot.LookVector * dist else cf.Position
	cam.CFrame = CFrame.new(pos) * rot
end

-- The match CameraController scales its own turns while `owner` exists (its
-- screen, destroyed with the match client); the lobby camera step stands down.
local cameraOwner: Instance? = nil
function SettingsApply.claimCamera(owner: Instance)
	cameraOwner = owner
end

local function cameraClaimed(): boolean
	local o = cameraOwner
	return o ~= nil and o.Parent ~= nil
end

local lobbyLast: Vector3? = nil
local function lobbyCameraStep()
	local cam = Workspace.CurrentCamera
	if not cam or cameraClaimed() or cam.CameraType ~= Enum.CameraType.Custom then
		lobbyLast = nil
		return
	end
	-- FIELD OF VIEW in the lobby's third person too (a case's FOV kick runs
	-- after this, Util/CaseOpening).
	cam.FieldOfView = math.clamp(num("fov"), CameraConfig.MIN_FOV, CameraConfig.MAX_FOV)
	local last = lobbyLast
	if last then
		SettingsApply.scaleTurn(cam, last, "hip")
	end
end

local function lobbyCameraRecord()
	local cam = Workspace.CurrentCamera
	if cam and not cameraClaimed() and cam.CameraType == Enum.CameraType.Custom then
		lobbyLast = cam.CFrame.LookVector
	end
end

-- COLOURBLIND + DAMAGE HIGHLIGHT ---------------------------------------------------

function SettingsApply.palette(): Config.Palette
	local mode = SettingsApply.get("colorblind")
	return (Config.PALETTES :: any)[mode] or Config.PALETTES.Off
end

-- The hit highlight's colours, or nil = keep the tuned per-hit colour (the
-- player left the row at its default and no colourblind swap applies).
function SettingsApply.hitColors(): (Color3?, Color3?)
	local flash: Color3? = nil
	local base: Color3? = nil
	if SettingsApply.get("highlightFlash") ~= PlayerSettings.default("highlightFlash") then
		flash = PlayerSettings.color(values, "highlightFlash")
	end
	if SettingsApply.get("highlightBase") ~= PlayerSettings.default("highlightBase") then
		base = PlayerSettings.color(values, "highlightBase")
	else
		base = SettingsApply.palette().hitBase
	end
	return flash, base
end

-- LIGHTING -------------------------------------------------------------------------

local lowLight = false
local lightSaved: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any -- light / effect -> its own Shadows / Enabled
local shadowsWanted = Lighting.GlobalShadows
local lightConns: { RBXScriptConnection } = {}
local KEEP_BLUR: { [string]: boolean } = {
	DuelsLoadingBlur = true,
	MapVoteBlur = true,
	ScopeBlur = true,
	FirewallHazeBlur = true,
	LobbyFoundBlur = true,
	LobbyMenuBlur = true,
	LockerV3Focus = true,
}

local function dimOne(inst: Instance)
	if lightSaved[inst] ~= nil then
		return
	end
	if inst:IsA("Light") and Config.LIGHT_CLASSES[inst.ClassName] then
		lightSaved[inst] = inst.Shadows
		inst.Shadows = false
	elseif
		Config.LOW_LIGHT_FX[inst.ClassName]
		and inst:IsA("PostEffect")
		and not KEEP_BLUR[inst.Name]
	then
		lightSaved[inst] = inst.Enabled
		inst.Enabled = false
	end
end

local function setLowLight(want: boolean)
	if want == lowLight then
		return
	end
	lowLight = want
	if want then
		shadowsWanted = Lighting.GlobalShadows
		Lighting.GlobalShadows = false
		table.insert(
			lightConns,
			Lighting:GetPropertyChangedSignal("GlobalShadows"):Connect(function()
				if Lighting.GlobalShadows then -- the server or a map set it
					shadowsWanted = true
					Lighting.GlobalShadows = false
				end
			end)
		)
		for _, d in Lighting:GetDescendants() do
			dimOne(d)
		end
		table.insert(lightConns, Lighting.DescendantAdded:Connect(dimOne))
		table.insert(lightConns, Workspace.DescendantAdded:Connect(dimOne))
		task.spawn(function()
			local all = Workspace:GetDescendants()
			for i, d in all do
				if not lowLight then
					return
				end
				dimOne(d)
				if i % 400 == 0 then
					task.wait()
				end
			end
		end)
	else
		for _, c in lightConns do
			c:Disconnect()
		end
		table.clear(lightConns)
		for inst, was in lightSaved do
			if inst.Parent then
				if inst:IsA("Light") then
					inst.Shadows = was
				elseif inst:IsA("PostEffect") then
					inst.Enabled = was
				end
			end
		end
		table.clear(lightSaved)
		Lighting.GlobalShadows = shadowsWanted
	end
end

-- TEXTURES -------------------------------------------------------------------------

local lowTex = false
local texHeld: { { variant: Instance, parent: Instance } } = {}
local texConn: RBXScriptConnection? = nil

local function holdVariant(d: Instance)
	if d:IsA("MaterialVariant") and d.Parent then
		table.insert(texHeld, { variant = d, parent = d.Parent :: Instance })
		d.Parent = nil -- parts fall back to the plain material on this client
	end
end

local function setLowTex(want: boolean)
	if want == lowTex then
		return
	end
	lowTex = want
	if want then
		for _, d in MaterialService:GetDescendants() do
			holdVariant(d)
		end
		texConn = MaterialService.DescendantAdded:Connect(function(d)
			task.defer(holdVariant, d)
		end)
	else
		if texConn then
			texConn:Disconnect()
			texConn = nil
		end
		for _, h in texHeld do
			if h.parent:IsDescendantOf(game) then
				h.variant.Parent = h.parent
			end
		end
		table.clear(texHeld)
	end
end

-- WORLD SIGNS (automatic quality's third step) -------------------------------------------

local guiCapped = false
local guiSaved: { [SurfaceGui]: number } = setmetatable({}, { __mode = "k" }) :: any
local guiConn: RBXScriptConnection? = nil

local function capGui(d: Instance)
	if d:IsA("SurfaceGui") and guiSaved[d] == nil then
		local cap = Config.LOW_GUI_DISTANCE
		if d.MaxDistance <= 0 or d.MaxDistance > cap then
			guiSaved[d] = d.MaxDistance
			d.MaxDistance = cap
		end
	end
end

local function setGuiCap(want: boolean)
	if want == guiCapped then
		return
	end
	guiCapped = want
	if want then
		guiConn = Workspace.DescendantAdded:Connect(capGui)
		task.spawn(function()
			for i, d in Workspace:GetDescendants() do
				if not guiCapped then
					return
				end
				capGui(d)
				if i % 400 == 0 then
					task.wait()
				end
			end
		end)
	else
		if guiConn then
			guiConn:Disconnect()
			guiConn = nil
		end
		for gui, was in guiSaved do
			gui.MaxDistance = was
		end
		table.clear(guiSaved)
	end
end

-- HUD ------------------------------------------------------------------------------

type HiddenGui = { wanted: boolean, conn: RBXScriptConnection }
local hiddenGuis: { [ScreenGui]: HiddenGui } = {}

local function guiHiddenBy(name: string): boolean
	if on("hideHud") then
		if table.find(Config.MATCH_HUD_GUIS, name) or table.find(Config.LOBBY_HUD_GUIS, name) then
			return true
		end
	end
	return table.find(Config.SIDE_TASK_GUIS, name) ~= nil and (on("hideSideTasks") or on("hideHud"))
end

local function hideGui(gui: ScreenGui, hide: boolean)
	local h = hiddenGuis[gui]
	if hide and not h then
		local entry: HiddenGui = {
			wanted = gui.Enabled,
			conn = gui:GetPropertyChangedSignal("Enabled"):Connect(function()
				if gui.Enabled then -- its owner showed it: remember, keep it hidden
					local e = hiddenGuis[gui]
					if e then
						e.wanted = true
					end
					gui.Enabled = false
				end
			end),
		}
		hiddenGuis[gui] = entry
		gui.Enabled = false
	elseif not hide and h then
		h.conn:Disconnect()
		hiddenGuis[gui] = nil
		gui.Enabled = h.wanted
	end
end

local function applyGuis()
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return
	end
	for _, g in playerGui:GetChildren() do
		if g:IsA("ScreenGui") then
			hideGui(g, guiHiddenBy(g.Name))
		end
	end
	for g, h in hiddenGuis do
		if not g.Parent then
			h.conn:Disconnect()
			hiddenGuis[g] = nil
		end
	end
end

-- AUDIO ----------------------------------------------------------------------------

local function soundGroup(name: string): SoundGroup
	local g = SoundService:FindFirstChild(name)
	if g and g:IsA("SoundGroup") then
		return g
	end
	local made = Instance.new("SoundGroup")
	made.Name = name
	made.Parent = SoundService
	return made
end

-- The Settings MUSIC group (lobby music, the win song).
function SettingsApply.musicGroup(): SoundGroup
	return soundGroup(Config.MUSIC_GROUP)
end

local function applyAudio()
	local master = num("masterVolume") / 100
	local sfx = master * num("sfxVolume") / 100
	soundGroup(Config.MUSIC_GROUP).Volume = master * num("musicVolume") / 100
	soundGroup(Config.SFX_GROUP).Volume = sfx
	local combat = SoundService:FindFirstChild(Config.COMBAT_GROUP)
	if combat and combat:IsA("SoundGroup") then
		combat.Volume = (Audio.GROUP_VOLUME.Master or 1) * sfx
	end
	local ui = SoundService:FindFirstChild(Config.UI_GROUP)
	if ui and ui:IsA("SoundGroup") then
		ui.Volume = master
	end
	UiSfx.setEnabled(SettingsApply.get("uiSounds") ~= false)
end

-- A sound nobody put in a group (the world, footsteps, abilities, cases)
-- joins SOUND EFFECTS; checked a frame later so its maker can group it first.
local function claimSound(d: Instance)
	if d:IsA("Sound") and d.SoundGroup == nil then
		d.SoundGroup = soundGroup(Config.SFX_GROUP)
	end
end

local function watchSounds(root: Instance)
	for _, d in root:GetDescendants() do
		claimSound(d)
	end
	root.DescendantAdded:Connect(function(d)
		if d:IsA("Sound") then
			task.defer(claimSound, d)
		end
	end)
end

-- VALUES ---------------------------------------------------------------------------

local function applyAll()
	movesAreRebound = movesRebound()
	setLowLight(autoLevel >= 1 or on("optimizedLighting"))
	setLowTex(autoLevel >= 3 or on("optimizedTextures"))
	setGuiCap(autoLevel >= 3)
	applyGuis()
	applyAudio()
	InputMode.setForced(SettingsApply.get("forceControls"))
	applyJumpKeys()
	local character = player.Character
	if character then
		-- AUTO SPRINT off: the run needs Sprint (Simulation/Movement reads it)
		character:SetAttribute("AutoSprint", SettingsApply.get("autoSprint") ~= false)
	end
	changedEvent:Fire()
end

-- AUTOMATIC QUALITY ----------------------------------------------------------------
-- A device that really runs slow gets the Settings screen's own OPTIMIZED LIGHTING, then OPTIMIZED VFX, by itself
-- (owner 2026-11-30: phones; live P50 about 45). Measured frame rate only, so a strong phone keeps its looks; it never
-- goes back up in a session (no flicker), and never touches the saved settings.
local function governor()
	local A = Config.AUTO
	local frames, from = 0, os.clock()
	local strikes = 0
	local quietUntil = os.clock() + A.grace
	local function restart()
		frames, from, strikes = 0, os.clock(), 0
		quietUntil = os.clock() + A.grace
	end
	UserInputService.WindowFocused:Connect(restart)
	UserInputService.WindowFocusReleased:Connect(function()
		quietUntil = math.huge -- in the background the frame rate means nothing
	end)
	player:GetAttributeChangedSignal("PlayZone"):Connect(restart)
	local connection: RBXScriptConnection? = nil
	connection = RunService.RenderStepped:Connect(function()
		local now = os.clock()
		if
			now < quietUntil
			or player:GetAttribute("LoadingScreen") == true
			or player:GetAttribute("DuelLoading") == true
		then
			frames, from = 0, now
			return
		end
		frames += 1
		if now - from < A.window then
			return
		end
		local fps = frames / (now - from)
		frames, from = 0, now
		strikes = if fps < A.low then strikes + 1 else 0
		if strikes < A.strikes then
			return
		end
		strikes = 0
		autoLevel += 1
		HealthLog.stage("auto quality", player, string.format("%d (%.0f fps)", autoLevel, fps))
		-- one fixed line per step: the Error Report groups by text, so it counts the devices that reach each
		warn(`[Perf] C auto quality {autoLevel}`)
		applyAll()
		if autoLevel >= A.levels and connection then
			connection:Disconnect()
		end
	end)
end

-- The lobby Settings screen's live edit (before the server's publish lands).
function SettingsApply.preview(v: Values)
	values = PlayerSettings.clean(v)
	applyAll()
end

local function fromReplica(sv: StringValue)
	if sv.Value == "" then
		return
	end
	local decoded = PlayerSettings.decode(sv.Value)
	if decoded then
		values = decoded
		applyAll()
	end
end

function SettingsApply.start()
	if started then
		return
	end
	started = true
	RunService:BindToRenderStep(
		"GGSettingsCam",
		Enum.RenderPriority.Camera.Value + 1,
		lobbyCameraStep
	)
	RunService:BindToRenderStep(
		"GGSettingsCamLast",
		Enum.RenderPriority.Last.Value,
		lobbyCameraRecord
	)
	-- a drifting left stick walks nowhere (after the control module's Move)
	RunService:BindToRenderStep(
		"GGSettingsDeadzone",
		Enum.RenderPriority.Input.Value + 1,
		function()
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if not humanoid then
				return
			end
			if SettingsApply.stickDrift(Enum.KeyCode.Thumbstick1) then
				humanoid:Move(Vector3.zero, false)
			end
			-- rebound WALK / STRAFE keys, and a held rebound JUMP repeats
			keyboardMove(humanoid)
			if
				jumpBound
				and not UserInputService:GetFocusedTextBox()
				and anyDown("kJump", true)
			then
				humanoid.Jump = true
			end
		end
	)
	applyAudio()
	-- the mix buses are made by their owners (AudioController, UiSfx): level them on arrival
	SoundService.ChildAdded:Connect(function(c)
		if c:IsA("SoundGroup") and (c.Name == Config.COMBAT_GROUP or c.Name == Config.UI_GROUP) then
			task.defer(applyAudio)
		end
	end)
	player.CharacterAdded:Connect(function(character)
		character:SetAttribute("AutoSprint", SettingsApply.get("autoSprint") ~= false)
	end)
	watchSounds(Workspace)
	watchSounds(SoundService)
	task.spawn(function()
		local playerGui = player:WaitForChild("PlayerGui")
		watchSounds(playerGui)
		playerGui.ChildAdded:Connect(function(g)
			if g:IsA("ScreenGui") then
				task.defer(function()
					hideGui(g, guiHiddenBy(g.Name))
				end)
			end
		end)
		local sv = player:WaitForChild(Settings.REPLICA, 60)
		if sv and sv:IsA("StringValue") then
			sv.Changed:Connect(function()
				fromReplica(sv)
			end)
			fromReplica(sv)
		end
		applyAll()
		governor()
	end)
end

return SettingsApply
