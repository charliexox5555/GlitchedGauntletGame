--!strict
-- Owns the local camera on top of Roblox's first-person camera module:
-- field of view (base + ADS zoom), recoil, shake, slide tilt, and smoothing
-- the followed position (Server Authority moves the character in uneven steps).
--
-- Recoil works by nudging Camera.CFrame after the camera module updates. The
-- module builds next frame's view from the current look vector, so a nudge
-- sticks (that's the part you have to pull down), while the "kick" part is
-- applied and then removed again over a few frames.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local CameraConfig = require(ReplicatedStorage.Shared.Config.Camera)
local Juice = require(ReplicatedStorage.Shared.Config.Juice)

local SettingsApply = require(ReplicatedStorage.Shared.SettingsApply)

local InputController = require(script.Parent.InputController)
local SlideTilt = require(script.Parent.Parent.Util.SlideTilt)

local CameraController = {}

local baseFov: number = CameraConfig.DEFAULT_FOV
local zoomFov: number? = nil
local zoomAlpha = 0
local zoomScoped = false -- the zoom is a sniper scope (WHILE SCOPED sensitivity)
local shakeScale = 1 -- Settings CAMERA SHAKES (0-1)
local rollSize = 0 -- radians: the lean setRoll asked for (Util/SlideTilt carries the curve)
local moveFov = 0
local targetMoveFov = 0
local MOVE_FOV_RATE = 8
-- A one-off FOV kick (a Dash): rises fast, then eases back.
local punchDegrees = 0
local punchAt = -math.huge
local punchTime = 0.3
-- A one-off roll (degrees, a sideways Dash) and position lead (a Dash lunge),
-- both applied fresh each frame on top of everything else.
local rollKickDegrees = 0
local rollKickFrom = 0 -- radians the last kick was at when this one began
local rollKickAt = -math.huge
local rollKickTime = 0.3
local lungeOffset = Vector3.zero
local lungeAt = -math.huge
local lungeTime = 0.3
-- The OS cursor stays hidden (the HUD draws a crosshair) unless something
-- frees the mouse: a menu, the map vote, or the player's own M key. Each
-- reason is held on its own, so one closing never re-locks another's mouse.
local cursorVisible = false
local freeReasons: { [string]: true } = {}
-- A see-through Modal button: in first person only a visible Modal button
-- lets the mouse move (Roblox), so it shows while any reason holds.
local modalButton: TextButton? = nil
local FREE_KEY = "Key"
-- A cap on how fast the view turns (radians/s, nil = none): Frozen. Last
-- frame's final look, to measure this frame's turn against.
local turnCap: number? = nil
local lastLook: Vector3? = nil

-- Recoil state, radians.
local pendingPitch = 0 -- not yet applied (smoothed in over a few frames)
local pendingYaw = 0
local kickPitch = 0 -- applied, and recovering back to 0 once firing stops
local kickYaw = 0
local kickRecoverTime = 0.3 -- the last shot's gun recoverTime
local lastKickAt = -math.huge
-- Recovery waits this long after a kick (so it starts when the spray stops).
local KICK_HOLD = 0.12

-- Shake on fire: a small noisy wobble that dies away (applied and removed again
-- each frame, so it never moves the aim).
-- Smoothed position the camera follows (see Config/Camera FOLLOW_*).
local followPos: Vector3? = nil
local followLast = Vector3.zero
local followVelocity = Vector3.zero
local followDt = 1 / 60

local shakeAmp = 0 -- radians
local shakePitch = 0 -- currently applied
local shakeYaw = 0
local SHAKE_DECAY = 16
local SHAKE_MAX = math.rad(1.2)
local SHAKE_FREQ = 38

-- How fast a shot's kick goes in (1/s): Juice.SHOT_FEEL.kickApplyRate.
local KICK_APPLY_RATE = Juice.SHOT_FEEL.kickApplyRate
-- View punch (Juice.SHOT_FEEL.viewPunch): a look-only jolt on each shot,
-- applied and taken back every frame like the shake, so it never moves the aim.
local viewPunchDegrees = 0
local viewPunchAt = -math.huge
local viewPunchTime = 0.1
local viewPunchFrom = 0 -- radians it rises from (a punch still going when the next lands)
local viewPunchApplied = 0

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- Someone else places the camera (death camera, spectating): `fn` runs each
-- frame instead of the follow, the turn cap and the lunge; FOV, recoil and
-- shake still apply on top. nil hands the camera back.
local override: ((cam: Camera, dt: number) -> ())? = nil
-- A placed camera's own field of view (the win cutscene keys it), else the base.
local overrideFov: number? = nil
function CameraController.setOverride(fn: ((cam: Camera, dt: number) -> ())?)
	override = fn
	overrideFov = nil
	lastLook = nil
end

-- Called by an override each frame it wants its own FOV (cleared with the override).
function CameraController.setOverrideFov(fov: number?)
	if fov and (fov ~= fov or fov == math.huge or fov == -math.huge) then
		return
	end
	overrideFov = fov
end

-- A scope's FOV: `zoom`x magnification of the player's own FOV.
function CameraController.scopeFov(zoom: number): number
	return 2 * math.deg(math.atan(math.tan(math.rad(baseFov / 2)) / math.max(zoom, 1)))
end

-- ADS zoom: `alpha` 0..1 blends from the base FOV to `fov`; `scoped` = a
-- sniper scope (its own sensitivity row).
function CameraController.setZoom(fov: number?, alpha: number, scoped: boolean?)
	zoomFov = fov
	zoomAlpha = math.clamp(alpha, 0, 1)
	zoomScoped = scoped == true
end

-- Aim assist's per-frame turn filter: (camera, last frame's look, dt). Runs
-- after the sensitivity scale, only while the player controls the camera.
local assistStep: ((cam: Camera, lastLook: Vector3, dt: number) -> ())? = nil
function CameraController.setAssist(fn: ((cam: Camera, lastLook: Vector3, dt: number) -> ())?)
	assistStep = fn
end

-- How far the zoom is in (0 hip .. 1 aimed): aim assist pulls harder in ADS.
function CameraController.zoomAlpha(): number
	return if zoomFov then zoomAlpha else 0
end

-- The player's FIELD OF VIEW (Settings), clamped to the slider's range.
function CameraController.setBaseFov(fov: number)
	if fov ~= fov then
		return
	end
	baseFov = math.clamp(fov, CameraConfig.MIN_FOV, CameraConfig.MAX_FOV)
end

-- One shot of recoil. `up`/`side` in degrees; `recover` = share that comes
-- back by itself, over `recoverTime` once the shooting stops.
function CameraController.kick(up: number, side: number, recover: number, recoverTime: number?)
	local upRad = math.rad(up)
	local sideRad = math.rad(side)
	pendingPitch += upRad
	pendingYaw += sideRad
	kickPitch += upRad * recover
	kickYaw += sideRad * recover
	kickRecoverTime = math.max(recoverTime or 0.3, 0.05)
	lastKickAt = os.clock()
end

-- A view punch: the view jolts up `degrees` within a frame or two, comes back
-- over `duration` seconds, dips a touch past level and settles. Look only.
function CameraController.viewPunch(degrees: number, duration: number)
	if degrees ~= degrees or duration ~= duration or duration <= 0 then
		return
	end
	viewPunchFrom = viewPunchApplied
	viewPunchDegrees = degrees * shakeScale
	viewPunchAt = os.clock()
	viewPunchTime = duration
end

local function viewPunchNow(): number
	local t = os.clock() - viewPunchAt
	local rise = Juice.SHOT_FEEL.viewPunchRise
	if t < 0 or t >= rise + viewPunchTime then
		return 0
	elseif t < rise then
		local top = math.rad(viewPunchDegrees)
		return viewPunchFrom + (top - viewPunchFrom) * t / rise
	end
	-- Back down with a small dip below level (about 9%), home at the end.
	local u = (t - rise) / viewPunchTime
	return math.rad(viewPunchDegrees) * math.exp(-4 * u) * math.cos(1.5 * math.pi * u)
end

-- Camera shake, in degrees of wobble (stacks up to a cap and dies away fast).
function CameraController.shake(degrees: number)
	if degrees ~= degrees or degrees <= 0 then
		return
	end
	shakeAmp = math.min(shakeAmp + math.rad(degrees * shakeScale), SHAKE_MAX)
end

-- The view may turn at most `degreesPerSecond` (nil lifts it), whatever the
-- input device: a frozen player creaks round instead of flicking.
function CameraController.setTurnCap(degreesPerSecond: number?)
	turnCap = if degreesPerSecond then math.rad(degreesPerSecond) else nil
end

-- Frees (or stops freeing) the mouse for `reason`: the cursor shows and the
-- view stops following the mouse while any reason holds.
function CameraController.freeMouse(reason: string, on: boolean)
	freeReasons[reason] = if on then true else nil
	cursorVisible = next(freeReasons) ~= nil
	local button = modalButton
	if button then
		button.Visible = cursorVisible
	end
end

-- Shows the OS cursor while a menu is open (the menus share one reason).
function CameraController.setCursorVisible(visible: boolean)
	CameraController.freeMouse("Menu", visible)
end

function CameraController.setRoll(degrees: number)
	-- The size stays while it eases back to upright (Util/SlideTilt).
	if degrees ~= 0 then
		rollSize = math.rad(degrees)
	end
	SlideTilt.set(if degrees ~= 0 then 1 else 0)
end

-- Extra FOV from movement (sprint/slide kick), eased in and out. Faded out while aiming.
function CameraController.setMoveFov(degrees: number)
	targetMoveFov = degrees
end

-- A quick FOV kick of `degrees` over `duration` seconds (Mod dashes).
function CameraController.punchFov(degrees: number, duration: number)
	if degrees ~= degrees or duration ~= duration or duration <= 0 then
		return
	end
	punchDegrees = degrees
	punchAt = os.clock()
	punchTime = duration
end

local function rollKickNow(): number
	local t = (os.clock() - rollKickAt) / rollKickTime
	if t >= 1 or t < 0 then
		return 0
	end
	-- Up fast (first 20%, eased so it never starts on a jolt), then eased back.
	local top = math.rad(rollKickDegrees)
	if t < 0.2 then
		local u = t / 0.2
		return rollKickFrom + (top - rollKickFrom) * u * u * (3 - 2 * u)
	end
	return top * (1 - (t - 0.2) / 0.8) ^ 2
end

-- A quick roll of `degrees` (positive leans left) that eases back over
-- `duration` seconds. A kick that lands on another carries on from where the
-- view is (2026-11-21: a melee hit's roll replaced the swing's lead roll from
-- zero, so the view snapped back ~1.6 degrees on every hit's contact).
function CameraController.rollKick(degrees: number, duration: number)
	if degrees ~= degrees or duration ~= duration or duration <= 0 then
		return
	end
	rollKickFrom = rollKickNow()
	rollKickDegrees = degrees
	rollKickAt = os.clock()
	rollKickTime = duration
end

-- Leads the camera by `offset` (world studs), then settles back with a small
-- overshoot, over `duration` seconds (a Dash: lunge, then settle).
function CameraController.lunge(offset: Vector3, duration: number)
	if offset.Magnitude ~= offset.Magnitude or duration ~= duration or duration <= 0 then
		return
	end
	lungeOffset = offset
	lungeAt = os.clock()
	lungeTime = duration
end

local function lungeNow(): Vector3
	local t = (os.clock() - lungeAt) / lungeTime
	if t >= 1 or t < 0 then
		return Vector3.zero
	end
	-- Lead (0 → 1 by 30%), swing back past rest (-0.25 at 70%: the settle), home.
	local k
	if t < 0.3 then
		k = math.sin(t / 0.3 * math.pi / 2)
	elseif t < 0.7 then
		local u = (t - 0.3) / 0.4
		k = 1 - 1.25 * (u * u * (3 - 2 * u))
	else
		local u = (t - 0.7) / 0.3
		k = -0.25 * (1 - u * u * (3 - 2 * u))
	end
	return lungeOffset * k
end

local function punchNow(): number
	local t = (os.clock() - punchAt) / punchTime
	if t >= 1 or t < 0 then
		return 0
	elseif t < 0.2 then
		return punchDegrees * t / 0.2
	end
	local k = 1 - (t - 0.2) / 0.8
	return punchDegrees * k * k
end

-- Moves the camera by how far the smoothed character position is from the
-- predicted one, so walking renders at an even pace. The prediction uses a
-- velocity measured from the positions themselves and a smoothed frame time:
-- the raw frame dt jitters (about 15%) and the root's AssemblyLinearVelocity
-- reads non-zero Y even standing still, and either one makes the camera shake.
local function smoothFollow(cam: Camera, dt: number)
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		followPos = nil
		return
	end
	local raw = root.Position
	local current = followPos
	if not current or (raw - current).Magnitude > CameraConfig.FOLLOW_SNAP or dt <= 0 then
		followPos = raw
		followLast = raw
		followVelocity = Vector3.zero
		return
	end
	followVelocity = followVelocity:Lerp(
		(raw - followLast) / dt,
		1 - math.exp(-CameraConfig.FOLLOW_VELOCITY_RATE * dt)
	)
	followLast = raw
	followDt += (dt - followDt) * (1 - math.exp(-CameraConfig.FOLLOW_VELOCITY_RATE * dt))
	local predicted = current + followVelocity * followDt
	local smoothed = predicted:Lerp(raw, 1 - math.exp(-CameraConfig.FOLLOW_CORRECTION * followDt))
	followPos = smoothed
	cam.CFrame += smoothed - raw
end

local function step(dt: number)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local placed = override
	if placed then
		placed(cam, dt)
	else
		-- Settings sensitivity: rescale this frame's turn (mouse, stick, touch)
		-- before anything else adds to it.
		local last = lastLook
		if last then
			local mode: SettingsApply.TurnMode = if zoomAlpha < 0.5
				then "hip"
				elseif zoomScoped then "scope"
				else "aim"
			local aimed = if zoomFov then lerp(baseFov, zoomFov, zoomAlpha) else baseFov
			local zoom = math.tan(math.rad(aimed / 2)) / math.tan(math.rad(baseFov / 2))
			SettingsApply.scaleTurn(cam, last, mode, zoom, dt)
			-- aim assist (Controllers/AimAssistController) bends this frame's turn
			local assist = assistStep
			if assist then
				assist(cam, last, dt)
			end
		end
		smoothFollow(cam, dt)
	end
	-- The camera module turned the view from last frame's look by this
	-- frame's input: keep only what the cap allows (it builds on this next).
	local cap, last = turnCap, lastLook
	if cap and last and not placed then
		local cf = cam.CFrame
		local look = cf.LookVector
		local angle = math.acos(math.clamp(last:Dot(look), -1, 1))
		local axis = last:Cross(look)
		local allowed = cap * dt
		if angle > allowed and axis.Magnitude > 1e-4 then
			local capped = CFrame.fromAxisAngle(axis.Unit, allowed):VectorToWorldSpace(last)
			cam.CFrame = CFrame.lookAt(cf.Position, cf.Position + capped)
		end
	end
	local lead = if placed then Vector3.zero else lungeNow()
	if lead ~= Vector3.zero then
		cam.CFrame += lead -- a position offset: rebuilt next frame, never builds up
	end

	-- FOV
	moveFov = lerp(moveFov, targetMoveFov, 1 - math.exp(-MOVE_FOV_RATE * dt))
	local zoomed = if zoomFov then lerp(baseFov, zoomFov, zoomAlpha) else baseFov
	local fov = if placed
		then (overrideFov or zoomed)
		else zoomed + (moveFov + punchNow()) * (1 - zoomAlpha)
	cam.FieldOfView = fov
	-- First person: the game draws its own crosshair, so hide the OS cursor.
	UserInputService.MouseIconEnabled = cursorVisible
	-- Keep aim speed consistent when zoomed.
	UserInputService.MouseDeltaSensitivity = math.clamp(zoomed / baseFov, 0.2, 1)

	-- Recoil: smooth the new kick in, then recover the recoverable share.
	local applyT = 1 - math.exp(-KICK_APPLY_RATE * dt)
	local dPitch = pendingPitch * applyT
	local dYaw = pendingYaw * applyT
	pendingPitch -= dPitch
	pendingYaw -= dYaw
	-- 95% of the recoverable climb returns within the gun's recoverTime.
	local recovering = os.clock() - lastKickAt > KICK_HOLD
	local recoverT = if recovering then 1 - math.exp(-3 / kickRecoverTime * dt) else 0
	local rPitch = kickPitch * recoverT
	local rYaw = kickYaw * recoverT
	kickPitch -= rPitch
	kickYaw -= rYaw
	local pitch = dPitch - rPitch
	local yaw = dYaw - rYaw

	-- Shake: swap last frame's offset for this frame's.
	shakeAmp *= math.exp(-SHAKE_DECAY * dt)
	local t = os.clock() * SHAKE_FREQ
	local sp = if shakeAmp > 1e-5 then math.noise(t, 0.31) * shakeAmp else 0
	local sy = if shakeAmp > 1e-5 then math.noise(0.73, t) * shakeAmp else 0
	local shakeRoll = if shakeAmp > 1e-5 then math.noise(t, 2.17) * shakeAmp * 1.5 else 0
	pitch += sp - shakePitch
	yaw += sy - shakeYaw
	shakePitch = sp
	local vp = if placed then 0 else viewPunchNow()
	pitch += vp - viewPunchApplied
	viewPunchApplied = vp
	shakeYaw = sy

	-- The slide's lean: the same curve as the crosshair and the gun (Util/SlideTilt).
	local roll = rollSize * SlideTilt.amount()

	local totalRoll = if placed then 0 else roll + shakeRoll + rollKickNow()
	if math.abs(pitch) > 1e-6 or math.abs(yaw) > 1e-6 or math.abs(totalRoll) > 1e-5 then
		local cf = cam.CFrame
		local rotation = CFrame.Angles(0, -yaw, 0) * (cf - cf.Position) * CFrame.Angles(pitch, 0, 0)
		cam.CFrame = CFrame.new(cf.Position) * rotation * CFrame.Angles(0, 0, totalRoll)
	end
	lastLook = cam.CFrame.LookVector
end

function CameraController.start()
	SlideTilt.start()
	RunService:BindToRenderStep("GGCamera", Enum.RenderPriority.Camera.Value + 1, step)
	local gui = Instance.new("ScreenGui")
	gui.Name = "MouseFree"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = -10
	local button = Instance.new("TextButton")
	button.Name = "Modal"
	button.Size = UDim2.fromOffset(1, 1)
	button.BackgroundTransparency = 1
	button.Text = ""
	button.AutoButtonColor = false
	button.Selectable = false
	button.Modal = true
	button.Visible = cursorVisible
	button.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	modalButton = button
	-- Settings: FOV and camera shake; the sensitivity is scaled in step()
	-- while this screen exists (the lobby camera step stands down).
	SettingsApply.claimCamera(gui)
	SettingsApply.onChanged(function()
		CameraController.setBaseFov(SettingsApply.get("fov"))
		shakeScale = math.clamp(SettingsApply.get("cameraShake") / 100, 0, 1)
	end)
	-- M (Config/Input FreeMouse): the player frees or re-locks the mouse.
	InputController.onPressed("FreeMouse", function()
		CameraController.freeMouse(FREE_KEY, not freeReasons[FREE_KEY])
	end)
	local player = Players.LocalPlayer
	local function syncSettings()
		local open = player:GetAttribute("GameSettingsOpen") == true
		CameraController.freeMouse("Settings", open)
		InputController.setEnabled(not open)
	end
	player:GetAttributeChangedSignal("GameSettingsOpen"):Connect(syncSettings)
	syncSettings()
end

return CameraController
