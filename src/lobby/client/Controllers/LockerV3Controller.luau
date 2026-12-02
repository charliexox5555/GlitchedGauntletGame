--!strict
-- The Locker v3 (vault/01 Design/Loadout and Power Deck.md → "Locker v3 mockup" and "Step 2 plan"; owner
-- 2026-11-26: "Yes, this direction"). RIVALS' weapon-page structure in our style:
--   * the stage is its own copy of the lobby's Locker room, 3,000 studs away where nobody walks
--     (Workspace.LockerV3Room, tools/studio/BuildLockerRoom.luau; owner 2026-11-26: "I can walk around and see
--     myself in the locker"): the camera at FOV 20 with depth of field on the armoury wall, the gun (in its
--     equipped skin) or the power card floating in the middle. Opening rises the camera behind a wipe (as v4 did).
--   * GUNS: the loadout card, the Primary and Secondary lists (Config/Loadout), EQUIP / UNLOCK (coins) /
--     TRY IN THE RANGE through LockerGunRequest (Services/LockerService; an unlock asks first in a confirm
--     window), SKIN opens a strip of EVERY skin of that gun: owned ones equip (LockerRequest), the rest preview
--     with their tier so players see what they work towards. Overview shows the gun's numbers (Config/Weapons).
--   * POWERS: the deck of 10 and every power; the power is a real 3D card (the draft card's face, the logo on
--     the back, a coloured edge) that leans toward the mouse, turns when dragged and flips; ADD TO DECK /
--     REMOVE through LockerModRequest.
--   * KNIFE: the knife and its skins.
-- The screen is Studio-built (StarterGui.LockerV3; the build script tools/studio/BuildLockerV3.luau, then
-- tools/studio/PromoteLockerV3.luau turned the mockup into templates: RowOwned / RowLocked, TileOwned /
-- TileLocked); the card is ReplicatedStorage.LockerV3Stage.PowerCard. This module fills and moves them.
--   * gun levels (vault/01 Design/Gun Levels.md): the Level card under an owned gun's Details (level, XP bar, the
--     next stat step, "Reward at LV N", LEVEL UP for coins through LockerGunRequest "level" after the confirm
--     window); the Overview shows the gun at your level (Shared/GunLevels.apply).
-- Not yet (build order step 3): contracts, statistics; their rows stay hidden.

local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local GunLoadout = require(ReplicatedStorage.Shared.GunLoadout)
local GunLevels = require(ReplicatedStorage.Shared.GunLevels)
local LevelRewards = require(ReplicatedStorage.Shared.LevelRewards)
local GunLevelsConfig = require(ReplicatedStorage.Shared.Config.GunLevels)
local InputMode = require(ReplicatedStorage.Shared.InputMode)
local LoadoutConfig = require(ReplicatedStorage.Shared.Config.Loadout)
local LobbyConfig = require(ReplicatedStorage.Lobby.Config)
local LobbyNet = require(ReplicatedStorage.Lobby.LobbyNet)
local Locker = require(ReplicatedStorage.Shared.Locker)
local ModLoadout = require(ReplicatedStorage.Shared.ModLoadout)
local Mods = require(ReplicatedStorage.Shared.Mods)
local ModsConfig = require(ReplicatedStorage.Shared.Config.Mods)
local PlayerData = require(ReplicatedStorage.Shared.PlayerData)
local CharmsConfig = require(ReplicatedStorage.Shared.Config.Charms)
local CharmRig = require(ReplicatedStorage.Shared.CharmRig)
local PlayZone = require(ReplicatedStorage.Shared.PlayZone)
local SkinArt = require(ReplicatedStorage.Shared.SkinArt)
local SkinCases = require(ReplicatedStorage.Shared.SkinCases)
local SkinsConfig = require(ReplicatedStorage.Shared.Config.Skins)
local SkinStore = require(ReplicatedStorage.Shared.SkinStore)
local ShopCatalog = require(ReplicatedStorage.Lobby.ShopCatalog)
local StateValues = require(ReplicatedStorage.Shared.StateValues)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local UiLayout = require(ReplicatedStorage.Shared.UiLayout)
local UiMotion = require(ReplicatedStorage.Shared.UiMotion)
local UiSfx = require(ReplicatedStorage.Shared.UiSfx)
local Weapons = require(ReplicatedStorage.Shared.Config.Weapons)

local CloseButton = require(script.Parent.Parent.Util.CloseButton)
local RangeTransition = require(script.Parent.Parent.Util.RangeTransition)
local PowerCardFace = require(script.Parent.Parent.Util.PowerCardFace)
local CharmThumbnail = require(script.Parent.Parent.Util.CharmThumbnail)
local Router = require(script.Parent.Parent.Util.Router)
local ArmedHideController = require(script.Parent.ArmedHideController)

local LockerV3Controller = {}

local player = Players.LocalPlayer

-- the stage (the lobby Locker room, LobbyV5.Shell.Locker; camera looking +X, screen right = +Z)
local ROOM_OFFSET = Vector3.new(0, 0, -3000) -- tools/studio/BuildLockerRoom.luau OFFSET
local STAGE = Vector3.new(80, 6.6, -1600) + ROOM_OFFSET
local CAMERA = CFrame.lookAt(
	Vector3.new(67, 7.8, -1600) + ROOM_OFFSET,
	Vector3.new(80, 6.8, -1600) + ROOM_OFFSET
)
local FOV = 20
local RISE, RISE_TIME = 14, 0.32 -- the camera lifts off as the wipe comes up (Locker v4's open)
local WIPE_IN, WIPE_OUT = 0.72, 0.6
local GUN_LENGTH = 4.1 -- every gun is scaled to about this long (pistols read as big as rifles)
local GUN_REST = CFrame.Angles(0, math.rad(14), 0)
	* CFrame.Angles(math.rad(-24), 0, 0)
	* CFrame.Angles(0, math.pi, 0)
local CARD_REST = CFrame.Angles(0, math.rad(90 - 12), 0)
local CARD_LIFT = Vector3.new(0, 0.3, 0)
local DRAG_YAW = math.rad(0.35) -- per pixel
local DRAG_PITCH = math.rad(0.3)
local STICK_YAW = math.rad(220) -- per second at full right-stick tilt
local STICK_DEAD = 0.2 -- right-stick dead zone
local EASE = 12
local HOVER_YAW, HOVER_PITCH = math.rad(10), math.rad(8)

local WHITE = Color3.new(1, 1, 1)
local PANEL = Color3.fromHex("07080B")
local CYAN = Color3.fromHex("3FE0F2")
local LOCKED_ROLE = Color3.fromHex("C8CCD4")
local INK = Color3.fromHex("17130A")
local GOLD = { Color3.fromHex("FFE066"), Color3.fromHex("F2A51C") }
local DARK = { Color3.fromHex("41444E"), Color3.fromHex("24262D") }
local LIGHT = { Color3.fromHex("FFFFFF"), Color3.fromHex("C9CED8") }

type Mode = "guns" | "powers" | "knife"

local gui: ScreenGui
local left: Frame
local right: Frame
local top: Frame
local bottom: Frame
local center: Frame
local ownedPanel: Frame
local lockedPanel: Frame
local powerPanel: Frame
local overviewCard: Frame
local lockPlate: Frame
local skinStrip: ScrollingFrame
local card: Model? = nil
local sweep: UIGradient? = nil

local isOpen = false
local mode: Mode = "guns"
local selectedGun = LoadoutConfig.STARTER.Primary
local selectedPower = ""
local previewLine = "Stock"
local previewCharm: string = ""
local stripMode: "none" | "skins" | "charms" = "none"
local rows: { [string]: GuiButton } = {}
local tiles: { [string]: GuiButton } = {}
local skinTiles: { GuiButton } = {}
local current: Model? = nil
local stageCharm: CharmRig.State? = nil
local centerOffset = CFrame.new()
local CHARM_GUNBAR_POS = UDim2.new(0, 215, 0, 40)
local stageFolder: Folder? = nil
local yaw, pitch, targetYaw, targetPitch = 0, 0, 0, 0
local dragging = false
local lastPos = Vector2.zero
local wipe: Frame? = nil
local passToken = 0
local confirmFrame: Frame? = nil
local confirmGun = ""
local confirmReturn: GuiObject? = nil -- the UNLOCK button: a controller's selection returns here
local hiddenGuis: { ScreenGui } = {}
local openConnections: { RBXScriptConnection } = {}
local savedCamType: Enum.CameraType? = nil
local savedFov = 70
local dof: DepthOfFieldEffect? = nil
local gunBusy = false
local modBusy = false
local toast: TextLabel? = nil
-- the confirm window's purpose ("unlock" a gun or buy a "level") and the level price it showed
local Confirm = { kind = "unlock", price = 0 }
-- Release-test fixes (2026-11-28, vault/02 Art/UI Locker.md → "Release #1 fixes"), kept in one table for Luau's
-- 200-local limit: `wide` = the skin strip takes the gun list's place (a narrow screen), `note` = the line over
-- the strip naming what's only a preview, `openZone` = the PlayZone the Locker opened in, `resetClose` = the
-- close button's hover reset, and the functions defined further down.
local Ui = {
	wide = false,
	note = nil :: TextLabel?,
	openZone = nil :: string?,
	previewGun = "",
	previewText = "",
	sideScale = 1,
	rightRoom = 0,
	rightTop = 0,
	resetClose = function() end,
	preview = function() end,
	skinSource = function(_gunId: string, _line: string): string
		return ""
	end,
	shrink = function(_root: Instance) end,
	sizeClose = function(_d: number) end,
	fit = function() end,
	stripOff = function() end,
	bullets = function(_id: string): string
		return ""
	end,
	lockTemplate = function(): Model?
		return nil
	end,
	fitRight = function() end,
	-- the first gun offer (Controllers/OnboardingController, vault/01 Design/First Session.md): the gun it opened on
	offerGun = "",
	OnbHighlight = require(script.Parent.Parent.Util.OnbHighlight),
	refreshOffer = function(_id: string, _owned: boolean) end,
}

local function find(parent: Instance, path: string): Instance
	local node: Instance = parent
	for name in string.gmatch(path, "[^%.]+") do
		node = node:WaitForChild(name, 10) :: Instance
	end
	return node
end
local function label(parent: Instance, path: string): TextLabel
	return find(parent, path) :: TextLabel
end
local function set(parent: Instance, path: string, prop: string, value: any)
	local node: any = find(parent, path)
	node[prop] = value
end
-- a button's click (by path under `parent`)
local function onPress(parent: Instance, path: string, fn: () -> ())
	local button = find(parent, path) :: GuiButton
	button.Activated:Connect(fn)
end

local function guns(): GunLoadout.Loadout
	return PlayerData.guns(player)
end
local function mods(): ModLoadout.Loadout
	return PlayerData.mods(player)
end
local function coins(): number
	local c = StateValues.get(player, "Coins")
	return if typeof(c) == "number" then c else 0
end
local function commas(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end
local function gunName(id: string): string
	local cfg = Weapons.get(id)
	return if cfg then cfg.displayName else id
end
local function equippedLine(gunId: string): string
	return Locker.equipped(player)[gunId] or "Stock"
end
local function equippedCharm(gunId: string): string?
	return PlayerData.equippedCharm(PlayerData.charms(player), gunId)
end

-- A short message over the bottom bar (refusals: not enough coins, busy, ...).
local function say(text: string)
	local t = toast
	if not t then
		return
	end
	t.Text = text
	t.TextTransparency = 0
	t.Visible = true
	local token = os.clock()
	t:SetAttribute("At", token)
	task.delay(2.2, function()
		if t:GetAttribute("At") == token then
			t.Visible = false -- (its UIStroke would still show at TextTransparency 1)
		end
	end)
end

-- a chunky button's colours and words (the template's Bg.Fill gradient and Label)
local function paint(button: Instance, colors: { Color3 }, words: string, ink: boolean)
	local bg = button:FindFirstChild("Bg")
	local fill = bg and bg:FindFirstChild("Fill")
	if fill and fill:IsA("UIGradient") then
		fill.Color = ColorSequence.new(colors[1], colors[2])
	end
	local l = button:FindFirstChild("Label")
	if l and l:IsA("TextLabel") then
		l.Text = words
		l.TextColor3 = if ink then INK else WHITE
		local stroke = l:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Enabled = not ink
		end
	end
end

-- feel: hover and press ------------------------------------------------------------------------------------------------

-- A chunky or round button grows a little on hover and dips on press, from its centre (memory: pops scale from
-- the centre). Its anchor moves to the centre first, keeping it where it was.
local function juice(b: GuiButton)
	if b:GetAttribute("Juiced") then
		return
	end
	b:SetAttribute("Juiced", true)
	local a = b.AnchorPoint
	local size = b.Size
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = b.Position
		+ UDim2.new(
			size.X.Scale * (0.5 - a.X),
			size.X.Offset * (0.5 - a.X),
			size.Y.Scale * (0.5 - a.Y),
			size.Y.Offset * (0.5 - a.Y)
		)
	local pop = Instance.new("UIScale")
	pop.Name = "Pop"
	pop.Parent = b
	UiMotion.button(b, pop, function() end, { hover = 1.05 })
end

-- A list row or tile brightens under the mouse (rows sit in layouts, so they don't move).
local function hoverTint(b: GuiButton)
	b.MouseEnter:Connect(function()
		local bg = b:FindFirstChild("Bg")
		if bg and bg:IsA("ImageLabel") and bg.ImageColor3 == PANEL then
			UiMotion.tween(bg, 0.12, { ImageTransparency = 0.12 })
		elseif b.BackgroundTransparency < 1 then
			UiMotion.tween(b, 0.12, { BackgroundColor3 = Color3.fromHex("24242A") })
		end
	end)
	b.MouseLeave:Connect(function()
		local bg = b:FindFirstChild("Bg")
		if bg and bg:IsA("ImageLabel") and bg.ImageColor3 == PANEL then
			UiMotion.tween(bg, 0.12, { ImageTransparency = 0.3 })
		elseif b.BackgroundTransparency < 1 then
			UiMotion.tween(b, 0.12, { BackgroundColor3 = Color3.fromHex("141418") })
		end
	end)
end

-- stage ---------------------------------------------------------------------------------------------------------

-- The locked gun's chains (owner 2026-11-28, after RIVALS' locked weapon screen; our faceted gold build,
-- tools/blender/build_locker_lock.py -> ReplicatedStorage.LockerV3Stage.LockChains): an X of four strands and a
-- big padlock floating just in front of the gun. An unlock breaks it: the strands fly out, the padlock drops.
-- `swapAt` times the drop-in every gun (and its lock) makes when it comes on the stage.
type LockBreak = {
	model: Model,
	base: CFrame,
	parts: { { part: BasePart, rel: CFrame } },
	start: number,
}
local Lock = {
	model = nil :: Model?,
	breaking = nil :: LockBreak?,
	swapAt = 0,
	PADLOCK = 1.15, -- studs across the padlock; the chains are long enough to run off the screen (owner 2026-11-28)
	FRONT = 1.5, -- studs in front of the gun, toward the camera
	SWAP = 0.42, -- s: a gun's drop-in
	BREAK = 0.8, -- s: the unlock's break
}

local function showGun(id: string, line: string, isLocked: boolean, charmOverride: string?)
	local folder = stageFolder
	CharmRig.destroy(stageCharm)
	stageCharm = nil
	if current then
		current:Destroy()
		current = nil
	end
	if not folder then
		return
	end
	local src = Locker.skinModel(id, line) or Locker.gunModel(id)
	if line ~= "Stock" and not Locker.skinModel(id, line) then
		SkinStore.want({ { line, SkinStore.modelName(id, line) } }) -- placed when it arrives
	end
	if not src then
		return
	end
	local m = src:Clone()
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
		elseif d:IsA("Script") or d:IsA("LocalScript") or d:IsA("Sound") then
			d:Destroy()
		end
	end
	m:PivotTo(CFrame.new())
	local _, size = m:GetBoundingBox()
	m:ScaleTo(
		m:GetScale() * math.clamp(GUN_LENGTH / math.max(size.X, size.Y, size.Z, 0.3), 0.8, 2.3)
	)
	m:PivotTo(CFrame.new())
	local box = m:GetBoundingBox()
	centerOffset = CFrame.new(box.Position)
	m.Parent = folder
	current = m
	if id ~= "Knife" then
		local cid: string? = if charmOverride ~= nil
			then (if charmOverride == "" then nil else charmOverride)
			elseif not isLocked then equippedCharm(id)
			else nil
		if cid then
			stageCharm = CharmRig.attach(m, cid, m:GetScale(), { mode = "anchored", gunId = id })
			if stageCharm then
				CharmRig.onFire(stageCharm, 0.6)
			end
		end
	end
	yaw = targetYaw - math.rad(50) -- a little swing in on every swap
	Lock.swapAt = os.clock()
	Lock.show(isLocked and id ~= "Knife")
end

function Ui.lockTemplate(): Model?
	local stage = ReplicatedStorage:FindFirstChild("LockerV3Stage")
	local m = stage and stage:FindFirstChild("LockChains")
	return if m and m:IsA("Model") then m else nil
end

function Lock.show(on: boolean)
	local old = Lock.model
	if old and (not on or old.Parent ~= stageFolder) then
		old:Destroy()
		Lock.model = nil
	end
	local folder = stageFolder
	local tpl = Ui.lockTemplate()
	if not on or Lock.model or not folder or not tpl then
		return
	end
	local m = tpl:Clone()
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
		end
	end
	-- sized by its padlock (measured along the pivot by tools/studio/InstallLockerLock.luau)
	local width = m:GetAttribute("PadlockWidth")
	if typeof(width) ~= "number" or width <= 0 then
		width = m:GetExtentsSize().X * 0.12 -- (no attribute: about its share of the whole X)
	end
	m:ScaleTo(m:GetScale() * Lock.PADLOCK / math.max(width :: number, 0.05))
	m.Parent = folder
	Lock.model = m
end

-- facing the camera, in front of the gun, with a slow float of its own
function Lock.pivot(t: number): CFrame
	local pos = STAGE + (CAMERA.Position - STAGE).Unit * Lock.FRONT
	return CFrame.lookAt(pos, CAMERA.Position)
		* CFrame.new(0, math.sin(t * 1.1) * 0.05, 0)
		* CFrame.Angles(0, 0, math.sin(t * 0.6) * 0.025)
end

-- the unlock: the chains break away (each strand out along its own diagonal and down), the shackle pops, the
-- padlock drops, everything fades; the gun stays
function Lock.breakIt()
	local m = Lock.model
	if not m then
		return
	end
	Lock.model = nil
	local base = m:GetPivot()
	local parts = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, { part = d, rel = base:ToObjectSpace(d.CFrame) })
		end
	end
	Lock.breaking = { model = m, base = base, parts = parts, start = os.clock() }
end

local LOCK_FLING: { [string]: Vector3 } = {
	ChainTL = Vector3.new(-1, 0.55, -0.4),
	ChainTR = Vector3.new(1, 0.55, -0.4),
	ChainBL = Vector3.new(-1, -0.55, -0.4),
	ChainBR = Vector3.new(1, -0.55, -0.4),
}

function Lock.step(t: number)
	local b = Lock.breaking
	if b then
		local k = math.clamp((t - b.start) / Lock.BREAK, 0, 1)
		if k >= 1 or not b.model.Parent then
			b.model:Destroy()
			Lock.breaking = nil
		else
			local out = 1 - (1 - k) ^ 3
			for _, e in b.parts do
				local fling = LOCK_FLING[e.part.Name]
				local offset = if fling
					then fling * (out * 3.6) + Vector3.new(0, -k * k * 2.2, 0)
					elseif e.part.Name == "Shackle" then Vector3.new(
						0,
						math.min(k * 5, 1) * 0.35 - k * k * 2.4,
						0
					)
					else Vector3.new(0, -k * k * 2.4, -k * 0.4)
				local spin = CFrame.Angles(0, 0, (if fling then fling.X else 0) * out * 0.6)
				e.part.CFrame = b.base * CFrame.new(offset) * e.rel * spin
				e.part.LocalTransparencyModifier = k * k
			end
		end
	end
	local m = Lock.model
	if m then
		-- the lock drops in with its gun
		local k = math.clamp((t - Lock.swapAt) / Lock.SWAP, 0, 1)
		local e = 1 - (1 - k) ^ 5
		m:PivotTo(
			Lock.pivot(t) * CFrame.new(0, (1 - e) * 0.9, 0) * CFrame.Angles(0, 0, (1 - e) * 0.25)
		)
	end
end

local function cardPivot(): CFrame
	local camera = workspace.CurrentCamera
	local t = os.clock()
	local bob = CFrame.new(0, math.sin(t * 1.3) * 0.05, 0)
	local hoverYaw, hoverPitch = 0, 0
	if not dragging and UserInputService.MouseEnabled then
		local m = UserInputService:GetMouseLocation()
		local size = camera.ViewportSize
		hoverYaw = math.clamp((m.X / size.X - 0.5) * 2, -1, 1) * HOVER_YAW
		hoverPitch = math.clamp((m.Y / size.Y - 0.5) * 2, -1, 1) * HOVER_PITCH
	end
	local turn = CFrame.fromAxisAngle(Vector3.yAxis, yaw + hoverYaw)
		* CFrame.fromAxisAngle(Vector3.zAxis, pitch + hoverPitch)
	return CFrame.new(STAGE + CARD_LIFT) * bob * turn * CARD_REST
end

local function onRender(dt: number)
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = FOV
	camera.CFrame = CAMERA
	local a = 1 - math.exp(-dt * EASE)
	yaw += (targetYaw - yaw) * a
	pitch += (targetPitch - pitch) * a
	local c = card
	if mode == "powers" then
		if c then
			local cf = cardPivot()
			c:PivotTo(cf)
			local look = cf.LookVector
			if sweep then
				sweep.Offset = Vector2.new(math.clamp(look.Z * 1.6 - look.Y * 0.8, -0.9, 0.9), 0)
			end
		end
	else
		if c then
			c:PivotTo(CFrame.new(0, -500, 0))
		end
		if current then
			local t = os.clock()
			local bob = CFrame.new(0, math.sin(t * 1.2) * 0.04, 0)
				* CFrame.Angles(0, math.sin(t * 0.7) * 0.03, 0)
			local turn = CFrame.fromAxisAngle(Vector3.yAxis, yaw)
				* CFrame.fromAxisAngle(Vector3.zAxis, pitch)
			-- a fresh gun rises into place (Quint out, no overshoot)
			local k = math.clamp((t - Lock.swapAt) / Lock.SWAP, 0, 1)
			local rise = CFrame.new(0, -((1 - k) ^ 5) * 0.35, 0)
			current:PivotTo(
				CFrame.new(STAGE) * rise * bob * turn * GUN_REST * centerOffset:Inverse()
			)
			if stageCharm then
				CharmRig.step(stageCharm, dt, stageCharm.point.WorldCFrame, false, 0)
			end
		end
	end
	Lock.step(os.clock())
end

-- guns ------------------------------------------------------------------------------------------------------------

local function setDetails(
	panel: Instance,
	name: string,
	role: string,
	roleColor: Color3,
	blurb: string
)
	label(panel, "Details.Name").Text = string.upper(name)
	local r = label(panel, "Details.Role")
	r.Text = role
	r.TextColor3 = roleColor
	set(panel, "Details.Slash", "BackgroundColor3", roleColor)
	label(panel, "Details.Blurb").Text = blurb
end

-- Overview: the gun's numbers as bars against the best in the active set.
local function fillOverview(id: string)
	local base = Weapons.get(id)
	if not base then
		return
	end
	-- the gun at your level (an owned gun): its reload, handling and spread as you'll have them
	local cfg = if guns().owned[id]
		then GunLevels.apply(base, GunLevels.levelOf(player, id))
		else base
	-- Average seconds per round: a burst gun's rounds come `burst.interval` apart, then the gap.
	local function interval(c: any): number
		local b = c.burst
		if b then
			return (c.fireInterval + (b.count - 1) * b.interval) / b.count
		end
		return c.fireInterval
	end
	local function dps(c: any): number
		return c.damage.body * (c.pellets or 1) / math.max(interval(c), 0.01)
	end
	local best = { dps = 1, rate = 1, mag = 1 }
	for _, list in { LoadoutConfig.PRIMARIES, LoadoutConfig.SECONDARIES } do
		for _, gid in list do
			local g = Weapons.get(gid)
			if g then
				best.dps = math.max(best.dps, dps(g))
				best.rate = math.max(best.rate, 1 / interval(g))
				best.mag = math.max(best.mag, g.magSize)
			end
		end
	end
	local c = cfg :: any
	local pellets = c.pellets or 1
	local stats = {
		{
			"DAMAGE",
			math.min(dps(c) / best.dps, 1),
			if pellets > 1
				then `{c.damage.body} × {pellets}`
				else `{c.damage.body} / {c.damage.head}`,
		},
		{
			"FIRE RATE",
			1 / interval(c) / best.rate,
			string.format("%.1f / s", 1 / interval(c)),
		},
		{
			"HANDLING",
			math.clamp(1 - (c.spread and c.spread.first or 1) / 2, 0.05, 1),
			string.format("%.2f° spread", c.spread and c.spread.first or 0),
		},
		{
			"MOBILITY",
			math.clamp((c.moveMultiplier or 1) / 1.05, 0.05, 1),
			string.format("%d%%", math.floor((c.moveMultiplier or 1) * 100 + 0.5)),
		},
		{
			"RELOAD",
			math.clamp(1.6 / math.max(c.reloadTime, 0.5), 0.05, 1),
			string.format("%.1f s", c.reloadTime),
		},
		{ "MAGAZINE", c.magSize / best.mag, tostring(c.magSize) },
	}
	local o = overviewCard
	for i, r in stats do
		local n = o:FindFirstChild("N" .. i)
		local b = o:FindFirstChild("B" .. i)
		local v = o:FindFirstChild("V" .. i)
		if n and n:IsA("TextLabel") then
			n.Text = r[1]
		end
		local fill = b and b:FindFirstChild("Fill")
		if fill and fill:IsA("Frame") then
			fill.Size = UDim2.fromScale(math.clamp(r[2], 0.04, 1), 1)
		end
		if v and v:IsA("TextLabel") then
			v.Text = r[3]
		end
	end
end

local function refreshLoadoutCard()
	local g = guns()
	for slotName, id in { Primary = g.primary, Secondary = g.secondary } do
		local slot = find(left, "Guns.Loadout." .. slotName)
		set(slot, "Render", "Image", Theme.GUN[id] or "")
		set(slot, "Name", "Text", string.upper(gunName(id)))
	end
end

local function styleRow(row: GuiButton, on: boolean)
	local bg = row:FindFirstChild("Bg")
	if bg and bg:IsA("ImageLabel") then
		bg.ImageColor3 = if on then WHITE else PANEL
		bg.ImageTransparency = if on then 0.8 else 0.3
	end
	local sel = row:FindFirstChild("Sel")
	if sel and sel:IsA("GuiObject") then
		sel.Visible = on
	end
end

local rebuildGunRows: () -> ()

local function refreshGunRows()
	local g = guns()
	-- A row is cloned from the owned or the locked template. The rows are built when the Locker loads, which
	-- can be before the save arrives (the starter pair only), so a gun owned since then rebuilds them; without
	-- this an equipped gun showed LOCKED and its price.
	for id, row in rows do
		if row:GetAttribute("BuiltOwned") ~= (g.owned[id] == true) then
			rebuildGunRows()
			break
		end
	end
	for id, row in rows do
		local owned = g.owned[id] == true
		local equipped = id == g.primary or id == g.secondary
		local tag = row:FindFirstChild("Equipped")
		if tag and tag:IsA("TextLabel") then
			tag.Visible = equipped
		end
		row:SetAttribute("Owned", owned)
		local lv = row:FindFirstChild("Level")
		if owned and lv and lv:IsA("TextLabel") then
			lv.Visible = GunLevels.levels(id)
			lv.Text = `LV {GunLevels.levelOf(player, id)}`
		end
		styleRow(row, id == selectedGun and mode ~= "knife")
	end
	local function count(list: { string }): number
		local n = 0
		for _, id in list do
			if g.owned[id] then
				n += 1
			end
		end
		return n
	end
	local list = find(left, "Guns.List")
	local hp = list:FindFirstChild("HeadPRIMARY")
	local hs = list:FindFirstChild("HeadSECONDARY")
	if hp then
		set(
			hp,
			"Count",
			"Text",
			`{count(LoadoutConfig.PRIMARIES)} / {#LoadoutConfig.PRIMARIES} OWNED`
		)
	end
	if hs then
		set(
			hs,
			"Count",
			"Text",
			`{count(LoadoutConfig.SECONDARIES)} / {#LoadoutConfig.SECONDARIES} OWNED`
		)
	end
	refreshLoadoutCard()
end

local refreshSkins: () -> ()
local refreshCharms: () -> ()
local refreshStrip: () -> () -- rebuilds the open strip only if what you own changed, else restyles it

-- The Level card (an owned gun): level, the bar, the next stat step, the next milestone and LEVEL UP for coins.
-- "LV 25: 250 COINS · STRIKE BOX" (the next gun milestone, Config/GunLevels.REWARDS via Shared/LevelRewards)
local function rewardAt(at: number): string
	local r = LevelRewards.gun(at)
	if not r then
		return `Reward at LV {at}`
	end
	local text = LevelRewards.label(r.coins, r.tickets, if r.item then { [r.item] = 1 } else nil)
	return if text ~= "" then `LV {at}: {text}` else `Reward at LV {at}`
end

local function refreshLevelCard(id: string)
	local levelCard = ownedPanel:FindFirstChild("Level")
	if not (levelCard and levelCard:IsA("Frame")) then
		return
	end
	local show = mode == "guns" and guns().owned[id] == true and GunLevels.levels(id)
	levelCard.Visible = show
	if not show then
		return
	end
	local total = GunLevels.read(player)[id] or 0
	local level, into, need = GunLevels.level(total)
	set(levelCard, "Number", "Text", tostring(level))
	set(
		levelCard,
		"Xp",
		"Text",
		if need > 0 then `{commas(into)} / {commas(need)} XP` else "MAX LEVEL"
	)
	local fill = find(levelCard, "Bar.Fill") :: Frame
	fill.Size = UDim2.fromScale(if need > 0 then math.clamp(into / need, 0.02, 1) else 1, 1)
	local nextCategory = GunLevels.category(level + 1)
	local nextLabel = levelCard:FindFirstChild("Next")
	if nextLabel and nextLabel:IsA("TextLabel") then
		nextLabel.Text = if nextCategory
			then string.format(
				"NEXT LEVEL  +%.1f%% %s",
				GunLevels.stepSize(nextCategory) * 100,
				(GunLevelsConfig.LABELS :: any)[nextCategory]
			)
			else "EVERY STAT STEP EARNED"
	end
	local at = GunLevels.nextMilestone(level)
	set(levelCard, "Reward.Text", "Text", if at then rewardAt(at) else "Every reward reached")
	set(levelCard, "Reward.Chip", "Visible", false) -- the rewards themselves come later (owner 2026-11-27)
	local row = levelCard:FindFirstChild("LevelUp")
	if not row then
		return
	end
	local price = GunLevels.coinPrice(total)
	local button = find(row, "Button") :: GuiButton
	button.Visible = price ~= nil
	if price then
		-- gold only when it is the one thing to do here (EQUIP is gold on a gun that isn't in the loadout)
		local g = guns()
		local inLoadout = id == g.primary or id == g.secondary
		paint(button, if inLoadout then GOLD else DARK, commas(price), inLoadout)
		set(row, "Title", "Text", "Level up now")
		set(
			row,
			"Sub",
			"Text",
			if coins() >= price
				then "Skip one level with coins"
				else `You need {commas(price - coins())} more coins`
		)
	else
		set(row, "Title", "Text", if need > 0 then "Play to level up" else "Max level")
		set(
			row,
			"Sub",
			"Text",
			if need > 0
				then `Coins level a gun up to LV {GunLevelsConfig.COIN.maxLevel}`
				else "Every stat step earned"
		)
	end
end

local function refreshGunPanel()
	local g = guns()
	local id = selectedGun
	local owned = g.owned[id] == true or mode == "knife"
	ownedPanel.Visible = owned
	lockedPanel.Visible = not owned
	powerPanel.Visible = false
	local role = LoadoutConfig.ROLES[id]
	if mode == "knife" then
		setDetails(
			ownedPanel,
			"Knife",
			"MELEE · SKINS ONLY",
			CYAN,
			"Everyone carries one. Pick a skin to make it yours."
		)
	else
		setDetails(
			if owned then ownedPanel else lockedPanel,
			gunName(id),
			if role then role[1] else "",
			if owned then CYAN else LOCKED_ROLE,
			if owned then (if role then role[2] else "") else Ui.bullets(id)
		)
	end
	local equipHolder = find(ownedPanel, "Equip") :: Frame
	equipHolder.Visible = mode ~= "knife"
	local actionsCard = find(ownedPanel, "Actions") :: Frame
	actionsCard.Visible = mode ~= "knife"
	if mode == "knife" then
		overviewCard.Visible = false
	end
	-- one Overview card, under whichever gun panel shows (a locked gun shows no stats: owner 2026-11-28)
	overviewCard.Parent = if owned then ownedPanel else lockedPanel
	if not owned then
		overviewCard.Visible = false
	end
	if not owned then
		local price = GunLoadout.price(id) or 0
		local buy = find(lockedPanel, "Unlock.Buy.Button")
		set(buy, "Label", "Text", commas(price))
		set(
			lockedPanel,
			"Unlock.Buy.Sub",
			"Text",
			if coins() >= price
				then "Yours forever, every mode"
				else `You need {commas(price - coins())} more coins`
		)
	end
	Ui.refreshOffer(id, owned)
	fillOverview(id)
	refreshLevelCard(id)
	-- a skin or charm being previewed in the open strip stays on the gun (a coin or save change refreshes this panel)
	if not (stripMode ~= "none" and Ui.previewGun == id) then
		previewLine = if owned then equippedLine(id) else "Stock"
		previewCharm = if owned and mode ~= "knife" then (equippedCharm(id) or "") else ""
	end
	Ui.previewGun = id
	showGun(id, previewLine, not owned, previewCharm)
	Ui.preview()
	refreshStrip()
	task.defer(Ui.shrink, right)
end

local gunPageSent = false
local function selectGun(id: string)
	if
		not gunPageSent
		and not PlayerData.guns(player).owned[id]
		and StateValues.get(player, "OnbSide") ~= nil
	then
		gunPageSent = true -- (a gun they don't own yet: both new-player sides send it alike)
		LobbyNet.event("OnboardingRequest"):FireServer("step", "gunpage")
	end
	if selectedGun ~= id then
		UiSfx.claim()
		UiMotion.slideIn(find(right, "Stack") :: GuiObject, 28, 0, 0, 0.24)
	end
	selectedGun = id
	refreshGunRows()
	refreshGunPanel()
end

-- skins: a strip of the owned skins for the gun on the stage (Locker v4's tray, simpler) --------------------------

-- Every skin of the gun: owned ones first (Locker order), then the rest by tier, so players see what's out there.
local function skinLines(gunId: string): { { line: string, owned: boolean } }
	local skins = PlayerData.skins(player)
	local owned, locked = {}, {}
	for _, line in Locker.linesFor(gunId) do
		if PlayerData.owns(skins, gunId, line) then
			table.insert(owned, { line = line, owned = true })
		else
			table.insert(locked, { line = line, owned = false })
		end
	end
	local function order(line: string): number
		local tier = SkinCases.tierOf(gunId, line)
		local def = tier and SkinsConfig.TIERS[tier]
		return if def then def.order else 99
	end
	table.sort(locked, function(a, b)
		local oa, ob = order(a.line), order(b.line)
		if oa ~= ob then
			return oa < ob
		end
		return a.line < b.line
	end)
	for _, e in locked do
		table.insert(owned, e)
	end
	return owned
end

local function skinGun(): string
	return if mode == "knife" then "Knife" else selectedGun
end

-- The strip's tiles (owner 2026-11-28, after RIVALS' skin row, in our look): each tile washed in its rarity
-- colour, a big padlock over anything you don't own, the name under the art, a green check on the equipped one,
-- BACK and a search box above the row. Tiles are built when the strip opens or the save changes; a click only
-- restyles them, so hover and press stay smooth (they were rebuilt on every click).
type StripTile = {
	button: GuiButton,
	key: string,
	name: string,
	owned: boolean,
	color: Color3,
	pop: UIScale,
	isOn: () -> boolean,
	onText: () -> string?,
}
local Strip = {
	tiles = {} :: { StripTile },
	query = "",
	bar = nil :: Frame?,
	search = nil :: TextBox?,
	GREEN = Color3.fromHex("2FD37A"),
	STOCK = Color3.fromHex("5A5F6A"),
	built = "", -- Strip.signature() of the tiles on show
}

-- the green check (a drawn tick, like CloseButton's drawn X: two rounded bars on a circle)
function Strip.check(parent: GuiObject): Frame
	local c = Instance.new("Frame")
	c.Name = "Check"
	c.Size = UDim2.fromOffset(26, 26)
	c.Position = UDim2.fromOffset(10, 8)
	c.BackgroundColor3 = Strip.GREEN
	c.BorderSizePixel = 0
	c.ZIndex = 6
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0.5, 0)
	round.Parent = c
	for _, spec in { { 7, 15, 9, 45 }, { 15, 12, 15, -45 } } do
		local bar = Instance.new("Frame")
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Position = UDim2.fromOffset(spec[1] + 1, spec[2])
		bar.Size = UDim2.fromOffset(spec[3], 4)
		bar.Rotation = spec[4]
		bar.BackgroundColor3 = WHITE
		bar.BorderSizePixel = 0
		bar.ZIndex = 7
		local bc = Instance.new("UICorner")
		bc.CornerRadius = UDim.new(0.5, 0)
		bc.Parent = bar
		bar.Parent = c
	end
	c.Parent = parent
	return c
end

-- One tile from the template. `selected` is read through Strip.selected() at restyle time.
function Strip.tile(
	order: number,
	key: string,
	name: string,
	owned: boolean,
	color: Color3,
	tierText: string?,
	art: (ImageLabel) -> (),
	isOn: () -> boolean,
	onText: () -> string?,
	onClick: () -> ()
)
	local tpl = find(skinStrip, "Template") :: GuiButton
	local t = tpl:Clone()
	t.Name = key
	t.LayoutOrder = order
	t.Visible = true
	t.AutoButtonColor = false
	set(t, "Name", "Text", string.upper(name))
	set(t, "Name", "TextTransparency", if owned then 0 else 0.2)
	local artLabel = find(t, "Art") :: ImageLabel
	art(artLabel)
	artLabel.ImageTransparency = if owned then 0 else 0.5
	local tier = t:FindFirstChild("Tier")
	if tier and tier:IsA("TextLabel") then
		tier.Visible = tierText ~= nil
		tier.Text = tierText or ""
		tier.TextColor3 = WHITE
		tier.TextTransparency = 0.15
	end
	-- the padlock: big, over the art's middle
	local lock = t:FindFirstChild("Lock")
	if lock and lock:IsA("GuiObject") then
		lock.Visible = not owned
		lock.AnchorPoint = Vector2.new(0.5, 0.5)
		lock.Position =
			UDim2.new(0.5, 0, 0, artLabel.Position.Y.Offset + artLabel.Size.Y.Offset / 2)
		lock.Size = UDim2.fromOffset(40, 40)
		lock.ZIndex = 6
		if lock:IsA("ImageLabel") then
			lock.Image = Theme.ICON.Padlock
			lock.ScaleType = Enum.ScaleType.Fit
			lock.ImageColor3 = WHITE
		end
	end
	Strip.check(t).Visible = false
	local pop = Instance.new("UIScale")
	pop.Name = "Pop"
	pop.Parent = t
	UiMotion.button(t, pop, function()
		onClick()
		Strip.restyle()
	end, { card = true })
	t.Parent = skinStrip
	table.insert(skinTiles, t)
	table.insert(Strip.tiles, {
		button = t,
		key = key,
		name = name,
		owned = owned,
		color = color,
		pop = pop,
		isOn = isOn,
		onText = onText,
	})
end

-- the key of the tile the stage shows now
function Strip.selected(): string
	return if stripMode == "charms"
		then (if previewCharm == "" then "NoneCharm" else previewCharm)
		else previewLine
end

function Strip.restyle()
	local sel = Strip.selected()
	local q = string.lower(Strip.query)
	for _, e in Strip.tiles do
		local on = e.key == sel
		local bg = e.button:FindFirstChild("Bg")
		if bg and bg:IsA("ImageLabel") then
			-- the rarity wash: deep in the dark, bright on the selected tile
			bg.ImageColor3 = PANEL:Lerp(e.color, if on then 0.85 else 0.45)
			bg.ImageTransparency = if on then 0 else 0.12
		end
		local check = e.button:FindFirstChild("Check")
		if check and check:IsA("GuiObject") then
			check.Visible = e.owned and e.isOn()
		end
		local onLabel = e.button:FindFirstChild("On")
		if onLabel and onLabel:IsA("TextLabel") then
			local text = e.onText()
			onLabel.Visible = text ~= nil
			onLabel.Text = text or ""
			onLabel.TextColor3 = WHITE
			onLabel.Position = UDim2.fromOffset(42, 12)
		end
		e.button.Visible = q == "" or string.find(string.lower(e.name), q, 1, true) ~= nil
	end
end

-- what the open strip shows that a save change can alter: the gun, and what you own of it
function Strip.signature(): string
	local gunId = skinGun()
	local parts = { stripMode, gunId }
	if stripMode == "skins" then
		local skins = PlayerData.skins(player)
		for _, line in Locker.linesFor(gunId) do
			table.insert(parts, if PlayerData.owns(skins, gunId, line) then "1" else "0")
		end
	elseif stripMode == "charms" then
		local data = PlayerData.charms(player)
		for _, def in CharmsConfig.all() do
			table.insert(parts, tostring(PlayerData.charmCopies(data, def.id)))
		end
	end
	return table.concat(parts, ",")
end

refreshStrip = function()
	if stripMode == "none" then
		return
	elseif mode == "guns" and not guns().owned[selectedGun] then
		Ui.stripOff() -- picked a locked gun with the strip open: it shows its chains instead
	elseif Strip.signature() == Strip.built then
		Strip.restyle()
	elseif stripMode == "skins" then
		refreshSkins()
	else
		refreshCharms()
	end
end

function Strip.clear()
	for _, t in skinTiles do
		t:Destroy()
	end
	table.clear(skinTiles)
	table.clear(Strip.tiles)
end

refreshSkins = function()
	Strip.clear()
	local gunId = skinGun()
	local gunOwned = mode == "knife" or guns().owned[gunId] == true
	for i, e in skinLines(gunId) do
		local line = e.line
		local tier = if line == "Stock" then nil else SkinCases.tierOf(gunId, line)
		local tierDef = tier and SkinsConfig.TIERS[tier]
		Strip.tile(
			i,
			line,
			if line == "Stock" then "Default" else line,
			e.owned,
			if tierDef then tierDef.color else Strip.STOCK,
			if tierDef then string.upper(tierDef.name) else nil,
			function(art: ImageLabel)
				art.Image = SkinArt.side(gunId, line) or Theme.GUN[gunId] or ""
			end,
			function(): boolean
				return gunOwned and equippedLine(gunId) == line
			end,
			function(): string?
				return nil
			end,
			function()
				previewLine = line
				showGun(gunId, line, false, previewCharm)
				if e.owned and gunOwned and line ~= equippedLine(gunId) then
					LobbyNet.event("LockerRequest"):FireServer("equip", gunId, line)
				end
				Ui.preview()
			end
		)
	end
	Strip.built = Strip.signature()
	Strip.restyle()
	task.defer(Ui.shrink, skinStrip)
end

local RARITY_ORDER: { [string]: number } = {
	Common = 1,
	Rare = 2,
	Epic = 3,
	Legendary = 4,
}

refreshCharms = function()
	Strip.clear()
	local gunId = skinGun()
	local gunOwned = guns().owned[gunId] == true and gunId ~= "Knife"
	local charmData = PlayerData.charms(player)
	Strip.tile(0, "NoneCharm", "None", true, Strip.STOCK, nil, function(art: ImageLabel)
		CharmThumbnail.clear(art)
		art.Image = ""
	end, function(): boolean
		return gunOwned and equippedCharm(gunId) == nil
	end, function(): string?
		return nil
	end, function()
		previewCharm = ""
		showGun(gunId, previewLine, false, "")
		if gunOwned and equippedCharm(gunId) ~= nil then
			LobbyNet.event("LockerRequest"):FireServer("charm", gunId, "")
		end
		Ui.preview()
	end)

	type CharmEntry = {
		def: CharmsConfig.CharmDef,
		copies: number,
		orderIdx: number,
	}
	local list: { CharmEntry } = {}
	for idx, def in CharmsConfig.all() do
		table.insert(list, {
			def = def,
			copies = PlayerData.charmCopies(charmData, def.id),
			orderIdx = idx,
		})
	end
	table.sort(list, function(a, b)
		local aOwned = a.copies > 0
		local bOwned = b.copies > 0
		if aOwned ~= bOwned then
			return aOwned
		end
		local ra = RARITY_ORDER[a.def.rarity] or 9
		local rb = RARITY_ORDER[b.def.rarity] or 9
		if ra ~= rb then
			return ra < rb
		end
		return a.orderIdx < b.orderIdx
	end)

	for i, e in list do
		local def = e.def
		local cid = def.id
		local isOwned = e.copies > 0
		Strip.tile(
			i,
			cid,
			if e.copies > 1 then `{def.name} x{e.copies}` else def.name,
			isOwned,
			ShopCatalog.RARITY_COLOR[def.rarity] or Strip.STOCK,
			string.upper(def.rarity),
			function(art: ImageLabel)
				art.Image = ""
				CharmThumbnail.mount(art, cid, not isOwned)
			end,
			function(): boolean
				return gunOwned and equippedCharm(gunId) == cid
			end,
			function(): string?
				-- a charm whose every copy hangs on other guns says where
				local usedGuns = PlayerData.charmGuns(PlayerData.charms(player), cid)
				if
					isOwned
					and equippedCharm(gunId) ~= cid
					and #usedGuns >= e.copies
					and #usedGuns > 0
				then
					return "ON " .. string.upper(gunName(usedGuns[1]))
				end
				return nil
			end,
			function()
				previewCharm = cid
				showGun(gunId, previewLine, false, cid)
				if isOwned and gunOwned and cid ~= equippedCharm(gunId) then
					LobbyNet.event("LockerRequest"):FireServer("charm", gunId, cid)
				end
				Ui.preview()
			end
		)
	end
	Strip.built = Strip.signature()
	Strip.restyle()
	task.defer(Ui.shrink, skinStrip)
end

-- A locked gun's few short lines (owner 2026-11-28: "I don't really want to see the stats and other things, maybe
-- just a little description like Rivals has"): its slot and class, how it fires, its line from Config/Loadout.
function Ui.bullets(id: string): string
	local cfg = Weapons.get(id) :: any
	local role = LoadoutConfig.ROLES[id]
	local lines: { string } = {}
	local slot = GunLoadout.slotOf(id)
	if cfg then
		table.insert(lines, `{slot or "Standard"} {string.lower(cfg.class or "weapon")}`)
		local pellets = cfg.pellets or 1
		local fire = if cfg.burst
			then `{cfg.burst.count}-round bursts`
			elseif cfg.fireMode == "Auto" then "Full auto"
			elseif cfg.fireMode == "Pump" then "Pump action"
			else "One shot per click"
		if pellets > 1 then
			fire ..= `, {pellets} pellets a shot`
		end
		table.insert(lines, fire)
	end
	if role then
		table.insert(lines, role[2])
	end
	for i, l in lines do
		lines[i] = "•  " .. l
	end
	return table.concat(lines, "\n")
end

-- Where a skin comes from, in the words the Shop and the pass use.
function Ui.skinSource(gunId: string, line: string): string
	local lineDef = SkinsConfig.LINES[line]
	local tier = SkinCases.tierOf(gunId, line)
	local tierDef = tier and SkinsConfig.TIERS[tier]
	local where = if lineDef and lineDef.pass
		then "THE BATTLE PASS"
		elseif tierDef and not tierDef.inCases then "THE SHOP"
		else "SKIN CASES"
	local what = if tierDef then string.upper(tierDef.name) .. " SKIN" else "SKIN"
	return `{what}  ·  GET IT FROM {where}`
end

-- What's on the stage that you can't use yet, said plainly (owner 2026-11-28: "It should be more clear when you
-- have a skin that you actually don't have unlocked"): a line over the strip while it's open and EQUIP turns into
-- PREVIEW ONLY. A locked gun wears the chains (Ui.lock) and opens no strip (owner 2026-11-28, second pass).
function Ui.preview()
	local note = Ui.note
	if mode == "powers" then
		lockPlate.Visible = false
		if note then
			note.Visible = false
		end
		return
	end
	local g = guns()
	local gunId = skinGun()
	local gunOwned = mode == "knife" or g.owned[gunId] == true
	local red = `<font color="#FF5A4E">NOT OWNED</font>`
	local text = ""
	if stripMode ~= "none" then
		if not PlayerData.owns(PlayerData.skins(player), gunId, previewLine) then
			text = `{red}  ·  {Ui.skinSource(gunId, previewLine)}`
		elseif
			mode == "guns"
			and previewCharm ~= ""
			and PlayerData.charmCopies(PlayerData.charms(player), previewCharm) <= 0
		then
			local def = CharmsConfig.get(previewCharm)
			local source = def and CharmsConfig.SOURCE_LABEL[def.source]
			local where = if not source
				then "THE SHOP"
				elseif def and def.source == "BattlePass" then "THE " .. source
				else "A " .. source
			text = `{red}  ·  CHARM  ·  GET IT FROM {where}`
		end
	end
	Ui.previewText = text
	if note then
		note.Text = text
		note.Visible = text ~= ""
	end
	local t = toast
	if t then
		t.Position = UDim2.new(
			0.5,
			0,
			0,
			if stripMode == "none" then -104 elseif text ~= "" then -190 else -154
		)
	end
	-- the 2D lock is only the fallback for a place without the 3D chains (ReplicatedStorage.LockerV3Stage.LockChains)
	lockPlate.Visible = mode == "guns" and not gunOwned and Ui.lockTemplate() == nil
	local equipButton = find(ownedPanel, "Equip.Button")
	if text ~= "" then
		paint(equipButton, DARK, "PREVIEW ONLY", false)
	elseif gunId == g.primary or gunId == g.secondary then
		paint(equipButton, DARK, "EQUIPPED", false)
	else
		paint(equipButton, GOLD, "EQUIP", true)
	end
	-- SKIN / CHARM only on a gun you own (the knife is everyone's)
	local owns = mode == "knife" or gunOwned
	set(bottom, "GunBar.Skin", "Visible", owns)
	set(bottom, "GunBar.Charm", "Visible", owns and mode == "guns")
	-- the round buttons that show stay centred (each slot is 110 wide in the 760 bar)
	local shown = 1 + (if owns then 1 else 0) + (if owns and mode == "guns" then 1 else 0)
	set(bottom, "GunBar", "Position", UDim2.fromOffset((760 - shown * 110) / 2, 40))
end

local function setStripMode(nextMode: "none" | "skins" | "charms")
	local was = stripMode
	if nextMode ~= "none" and mode == "guns" and not guns().owned[selectedGun] then
		nextMode = "none" -- a locked gun shows its chains, not its skins (owner 2026-11-28)
	end
	stripMode = nextMode
	local open = nextMode ~= "none"
	skinStrip.Visible = open
	if Strip.bar then
		(Strip.bar :: Frame).Visible = open
	end
	set(bottom, "Hint", "Visible", not open)
	-- the knife has no gun list; on a narrow screen the open strip takes the list's place (fit() sets Ui.wide)
	set(left, "Guns", "Visible", mode == "guns" and not (open and Ui.wide))
	if open then
		overviewCard.Visible = false -- (the strip sits where a long right column would end)
	elseif was ~= "none" and (mode == "knife" or GunLoadout.slotOf(selectedGun)) then
		refreshGunPanel() -- a preview ends with its strip: the gun goes back to what you own
	end
	if open and was ~= nextMode then
		skinStrip.CanvasPosition = Vector2.zero -- every strip starts at its left end
		Strip.query = ""
		local box = Strip.search
		if box then
			box.Text = ""
			box.PlaceholderText = if nextMode == "charms" then "Search charms" else "Search skins"
		end
	end
	if nextMode == "skins" then
		refreshSkins()
	elseif nextMode == "charms" then
		refreshCharms()
	end
	if open and was ~= nextMode then
		UiMotion.slideIn(skinStrip, 0, 40, 0, 0.26)
		if Strip.bar then
			UiMotion.slideIn(Strip.bar, 0, 30, 0.03, 0.26)
		end
		-- the tiles come in a beat apart, popping from their centres (Quint, no overshoot)
		for i, e in Strip.tiles do
			if i <= 9 then
				UiMotion.popIn(e.pop, (i - 1) * 0.025, 0.85)
			end
		end
	end
	Ui.preview()
end

Ui.stripOff = function()
	setStripMode("none")
end

-- powers -----------------------------------------------------------------------------------------------------------

local function pathNote(def: any, p: string): string
	local best: string? = nil
	for k, v in def.levels do
		if
			string.sub(k, 1, 1) == p
			and typeof(v) == "table"
			and v.note
			and (not best or k < best)
		then
			best = k
		end
	end
	local note = if best then def.levels[best].note else ""
	note = string.gsub(note, "^[^:]+: ", "")
	return string.upper(string.sub(note, 1, 1)) .. string.sub(note, 2)
end

local function fillCard(id: string, owned: boolean)
	local c = card
	if c then
		PowerCardFace.fill(c, id, if owned then "" else "POWER PACK")
	end
end

local function refreshDeck()
	local m = mods()
	local deck = find(left, "Powers.Deck")
	local i = 0
	for _, id in ModsConfig.ORDER do
		if m.equipped[id] and Mods.isBuilt(id) then
			i += 1
			local slot = deck:FindFirstChild("Slot" .. i)
			local def = Mods.def(id)
			if slot and def then
				set(slot, "Art", "Image", Theme.CARD_ART[id] or "")
				set(slot, "Band", "Visible", true)
				set(slot, "Band", "BackgroundColor3", Theme.ROLE[def.role] or WHITE)
				set(slot, "Name", "Text", string.upper(def.name))
				set(slot, "Plus", "Visible", false)
			end
		end
	end
	for j = i + 1, ModsConfig.DECK_SIZE do
		local slot = deck:FindFirstChild("Slot" .. j)
		if slot then
			set(slot, "Art", "Image", "")
			set(slot, "Band", "Visible", false)
			set(slot, "Name", "Text", "")
			set(slot, "Plus", "Visible", true)
		end
	end
	set(deck, "Count", "Text", `{i} / {ModsConfig.DECK_SIZE}`)
	local owned = 0
	for id, tile in tiles do
		local has = m.owned[id] == true
		if has then
			owned += 1
		end
		local tag = tile:FindFirstChild("InDeck")
		if tag and tag:IsA("GuiObject") then
			tag.Visible = m.equipped[id] == true
		end
	end
	local head = find(left, "Powers.List"):FindFirstChild("HeadALL POWERS")
	if head then
		local n = 0
		for _ in tiles do
			n += 1
		end
		set(head, "Count", "Text", `{owned} / {n} OWNED`)
	end
end

local function refreshPowerPanel()
	local id = selectedPower
	local def = Mods.def(id)
	if not def then
		return
	end
	local m = mods()
	local owned = m.owned[id] == true
	local roleColor = Theme.ROLE[def.role] or WHITE
	fillCard(id, owned)
	setDetails(
		powerPanel,
		def.name,
		string.upper(def.role) .. (if owned then "" else " · LOCKED"),
		roleColor,
		((def.levels.L1 :: any).note or "") .. "."
	)
	for _, p in { "A", "B", "G" } do
		set(
			powerPanel,
			"Paths.Path" .. p .. ".Name",
			"Text",
			string.upper((def.paths :: any)[p] or "")
		)
		set(powerPanel, "Paths.Path" .. p .. ".Note", "Text", pathNote(def, p))
		if p ~= "G" then
			set(powerPanel, "Paths.Path" .. p .. ".Chip", "BackgroundColor3", roleColor)
		end
	end
	local b = find(powerPanel, "DeckButton.Button")
	if not owned then
		paint(b, GOLD, "OPEN POWER PACKS", true)
	elseif m.equipped[id] then
		paint(
			b,
			DARK,
			if ModLoadout.canUnequip(m, id) then "IN DECK · REMOVE" else "IN DECK",
			false
		)
	else
		paint(b, GOLD, if ModLoadout.canEquip(m, id) then "ADD TO DECK" else "DECK FULL", true)
	end
	for tid, tile in tiles do
		local sel = tile:FindFirstChild("Sel")
		if sel and sel:IsA("GuiObject") then
			sel.Visible = tid == id
		end
	end
end

local function selectPower(id: string, spin: boolean)
	if selectedPower ~= id then
		UiMotion.slideIn(find(right, "Stack") :: GuiObject, 28, 0, 0, 0.24)
	end
	selectedPower = id
	refreshPowerPanel()
	if spin then
		yaw = targetYaw - 2 * math.pi -- a fresh card flips in: one full turn into place
	end
end

-- tabs -------------------------------------------------------------------------------------------------------------

local function setMode(newMode: Mode)
	mode = newMode
	local tabName = if newMode == "guns"
		then "GUNS"
		elseif newMode == "powers" then "POWERS"
		else "KNIFE"
	for _, b in find(top, "Tabs"):GetChildren() do
		if b:IsA("GuiButton") then
			local active = b:GetAttribute("Tab") == tabName
			paint(b, if active then LIGHT else DARK, b:GetAttribute("Tab") :: string, active)
			local bg = b:FindFirstChild("Bg")
			if bg and bg:IsA("ImageLabel") then
				bg.ImageTransparency = if active then 0 else 0.3
			end
		end
	end
	local gunsMode = newMode ~= "powers"
	-- the gun list only on GUNS (owner 2026-11-28: "Side bar of guns should not show up when you have knife selected")
	set(left, "Guns", "Visible", newMode == "guns")
	set(left, "Powers", "Visible", not gunsMode)
	set(bottom, "GunBar", "Visible", gunsMode)
	set(bottom, "PowerBar", "Visible", not gunsMode)
	if gunsMode then
		local showCharmBtn = newMode == "guns"
		set(bottom, "GunBar.Charm", "Visible", showCharmBtn)
		set(
			bottom,
			"GunBar",
			"Position",
			if showCharmBtn
				then CHARM_GUNBAR_POS
				else (find(bottom, "PowerBar") :: GuiObject).Position
		)
	end
	targetYaw, targetPitch = 0, 0
	setStripMode("none")
	-- the new tab's list and cards come in from their sides
	if newMode ~= "knife" then
		UiMotion.slideIn(
			find(left, if gunsMode then "Guns" else "Powers") :: GuiObject,
			-40,
			0,
			0,
			0.3
		)
	end
	UiMotion.slideIn(find(right, "Stack") :: GuiObject, 40, 0, 0.03, 0.3)
	if gunsMode then
		if newMode == "knife" then
			selectedGun = "Knife"
		elseif not GunLoadout.slotOf(selectedGun) then
			selectedGun = guns().primary
		end
		refreshGunRows()
		refreshGunPanel()
		if newMode == "knife" then
			setStripMode("skins") -- skins are all the knife has: its strip opens with the tab
		end
		if isOpen then
			Ui.fit() -- the strip's room depends on the gun list showing
		end
	else
		CharmRig.destroy(stageCharm)
		stageCharm = nil
		if current then
			current:Destroy()
			current = nil
		end
		Lock.show(false)
		ownedPanel.Visible = false
		lockedPanel.Visible = false
		lockPlate.Visible = false
		powerPanel.Visible = true
		refreshDeck()
		if selectedPower == "" or not tiles[selectedPower] then
			for _, id in ModsConfig.ORDER do
				if tiles[id] then
					selectedPower = id
					break
				end
			end
		end
		selectPower(selectedPower, true)
	end
end

local function refreshCoins()
	local amount = find(gui, "TopRight.Coins.Amount") :: TextLabel
	amount.Text = commas(coins())
end

-- open / close -------------------------------------------------------------------------------------------------------

local function hideOthers()
	for _, g in player.PlayerGui:GetChildren() do
		if
			g:IsA("ScreenGui")
			and g ~= gui
			and g.Enabled
			and g.Name ~= "LockerWipe"
			and not g:GetAttribute("KeepWithLocker")
		then
			g.Enabled = false
			if not table.find(hiddenGuis, g) then
				table.insert(hiddenGuis, g)
			end
		end
	end
end

-- Phones (vault/02 Art/UI Device Check 2026-11-27.md): the screen is edge to edge (ScreenInsets None, so the stage
-- and shades cover the notch), but the panels keep to the device safe area, and the left column starts under
-- Roblox's top-bar buttons (on a 401 px tall phone its loadout card sat under them).
-- Release test 2026-11-28 (owner on phones: text overlap, Back / Skin / Charm under the iPhone's home bar, the skin
-- strip over the gun list): on touch screens the panels are boosted (Config.LOCKER_TOUCH), the bottom bar keeps
-- `homeGap` above the home indicator, the lists get shorter instead of the column smaller, the right column shrinks
-- only if its cards would reach the coins or the round buttons, and the strip fills the space between the columns
-- (or takes the gun list's place when that's too narrow). Desktop keeps its layout; only the strip now stops at the
-- columns.
local LIST_TOP = 96 -- design px: the left column's top (Loadout / Deck)
local EDGE_GAP = 6 -- px between Roblox's buttons and our panels
local function place(obj: GuiObject, pos: UDim2)
	StateValues.set(obj, "Home", pos) -- UiMotion.slideIn eases to the home
	obj.Position = pos
end
-- design px inside Left / Bottom (the Studio template): the lists' tops, the shortest list, the column's width,
-- and the round buttons' top above Bottom's foot
local COLUMN = { gunsList = 276, powersList = 394, minList = 150, width = 480, gunBar = 136 }
local function fit()
	local size = gui.AbsoluteSize
	local s = size.Y / 1080
	local touchCfg = LobbyConfig.LOCKER_TOUCH
	local family = UiLayout.family()
	local touch = family == "Phone" or family == "Tablet"
	local boost = if family == "Phone"
		then touchCfg.phoneBoost
		elseif family == "Tablet" then touchCfg.tabletBoost
		else 1
	local sb = s * boost
	for _, c in gui:GetChildren() do
		local u = c:FindFirstChild("Fit")
		if u and u:IsA("UIScale") then
			u.Scale = sb
		end
	end
	-- the safe area and Roblox's buttons, in this screen's pixels
	local full = GuiService:GetInsetArea(Enum.ScreenInsets.None)
	local safe = GuiService:GetInsetArea(Enum.ScreenInsets.DeviceSafeInsets)
	local padL, padR = math.max(safe.Min.X - full.Min.X, 0), math.max(full.Max.X - safe.Max.X, 0)
	local padT, padB = math.max(safe.Min.Y - full.Min.Y, 0), math.max(full.Max.Y - safe.Max.Y, 0)
	if touch then
		padB += touchCfg.homeGap -- the home indicator / gesture bar (not every phone reports it as unsafe)
	end
	local inset = GuiService.TopbarInset
	local guiTop = full.Min.Y + GuiService:GetGuiInset().Y -- TopbarInset is screen pixels
	local barBottom = if inset.Height > 0 then inset.Max.Y - guiTop else padT
	local barRight = if inset.Height > 0 then inset.Min.X - full.Min.X else 0

	-- the bottom bar's round buttons, in screen px
	local barTop = size.Y - padB - COLUMN.gunBar * sb
	local gunBar = find(bottom, "GunBar") :: GuiObject
	local barLeft = size.X / 2 + (gunBar.Position.X.Offset - 380) * sb

	-- left column: under Roblox's buttons; its lists get shorter before it gets smaller, and it stops above the
	-- round buttons where they share its width (a narrow phone)
	local listTop = math.max(barBottom + EDGE_GAP, padT)
	local function columnFit(foot: number): number
		return math.min(sb, (foot - listTop) / (COLUMN.powersList - LIST_TOP + COLUMN.minList))
	end
	local foot = size.Y - padB - EDGE_GAP
	local fitL = columnFit(foot)
	if padL + COLUMN.width * fitL + EDGE_GAP > barLeft then
		foot = barTop - EDGE_GAP
		fitL = columnFit(foot)
	end
	local leftFit = left:FindFirstChild("Fit")
	if leftFit and leftFit:IsA("UIScale") then
		leftFit.Scale = fitL
	end
	local room = (foot - listTop) / fitL + LIST_TOP -- the column's foot in its own design px
	for _, spec in
		{
			{ path = "Guns.List", top = COLUMN.gunsList },
			{ path = "Powers.List", top = COLUMN.powersList },
		}
	do
		local list = find(left, spec.path) :: GuiObject
		local base = list:GetAttribute("BaseHeight")
		if typeof(base) ~= "number" then
			base = list.Size.Y.Offset
			list:SetAttribute("BaseHeight", base)
		end
		local h = math.clamp(room - spec.top, COLUMN.minList, base :: number)
		list.Size = UDim2.new(list.Size.X, UDim.new(0, math.floor(h)))
	end
	place(left, UDim2.fromOffset(padL, math.max(padT, listTop - LIST_TOP * fitL)))
	-- right column (its cards sit at the foot of a 1080 frame) and coins: inside the safe area, the cards above
	-- the round buttons where those reach under them (a narrow phone) and below the coins; Ui.fitRight
	Ui.sideScale = sb
	local gunBarRight = size.X / 2 + (gunBar.Position.X.Offset + gunBar.Size.X.Offset - 380) * sb
	local rightLeft = size.X - padR - 472 * sb
	Ui.rightRoom = (if gunBarRight + EDGE_GAP > rightLeft then barTop else size.Y - padB)
		- EDGE_GAP
		- padT
	Ui.rightTop = 110 * sb -- the coins' row
	place(right, UDim2.new(1, -padR, 0, padT))
	Ui.fitRight()
	Ui.sizeClose(math.max(58, 46 / sb))
	local topRight = gui:FindFirstChild("TopRight")
	if topRight and topRight:IsA("GuiObject") then
		place(topRight, UDim2.new(1, -padR, 0, padT))
	end
	place(bottom, UDim2.new(0.5, 0, 1, -padB))
	-- the skin strip: between the columns, or (too narrow) from the left edge in the gun list's place
	local leftEdge = padL + COLUMN.width * fitL + 12
	local rightEdge = size.X - padR - 472 * (find(right, "Fit") :: UIScale).Scale - 12
	local wide = (rightEdge - leftEdge) / sb < touchCfg.stripMin
	if mode ~= "guns" then
		leftEdge = size.X - rightEdge -- no gun list (KNIFE): centred on the screen
	elseif wide then
		leftEdge = padL + 12
	end
	local stripW = math.min(1060, (rightEdge - leftEdge) / sb)
	local stripX = ((leftEdge + rightEdge) / 2 - size.X / 2) / sb
	skinStrip.Size =
		UDim2.new(0, math.floor(stripW), skinStrip.Size.Y.Scale, skinStrip.Size.Y.Offset)
	skinStrip.Position = UDim2.new(0.5, math.floor(stripX), 0, 30)
	local note = Ui.note
	if note then
		note.Position = UDim2.new(0.5, math.floor(stripX), 0, -154)
		note.Size = UDim2.fromOffset(math.max(math.floor(stripW), 400), note.Size.Y.Offset)
	end
	local bar = Strip.bar
	if bar then
		place(bar, UDim2.new(0.5, math.floor(stripX), 0, -106))
		bar.Size = UDim2.fromOffset(math.floor(stripW), bar.Size.Y.Offset)
		local field = bar:FindFirstChild("Search")
		if field and field:IsA("GuiObject") then
			field.Size = UDim2.fromOffset(
				math.clamp(math.floor(stripW) - 140, 120, 360),
				field.Size.Y.Offset
			)
		end
	end
	if wide ~= Ui.wide then
		Ui.wide = wide
		set(left, "Guns", "Visible", mode == "guns" and not (stripMode ~= "none" and wide))
	end
	-- the title + tabs: centred, slid (and on a small phone made smaller) to sit between Roblox's buttons and the
	-- coins (2026-11-29: the coins covered KNIFE on a 667 px phone)
	local topX = 0
	local title = top:FindFirstChild("Title")
	local tabs = top:FindFirstChild("Tabs")
	if title and title:IsA("TextLabel") and tabs and tabs:IsA("GuiObject") then
		local slack = title.AbsoluteSize.X - title.TextBounds.X
		local alignShift = if title.TextXAlignment == Enum.TextXAlignment.Right
			then slack
			elseif title.TextXAlignment == Enum.TextXAlignment.Center then slack / 2
			else 0
		local middle = gui.AbsolutePosition.X + size.X / 2
		local shifted = top.AbsolutePosition.X - (middle - top.AbsoluteSize.X / 2) -- the slide it has now
		local from = title.AbsolutePosition.X + alignShift - shifted - middle
		local to = tabs.AbsolutePosition.X - shifted - middle
		for _, tab in tabs:GetChildren() do
			if tab:IsA("GuiObject") and tab.Visible then
				to = math.max(to, tab.AbsolutePosition.X + tab.AbsoluteSize.X - shifted - middle)
			end
		end
		local least = gui.AbsolutePosition.X
			- middle
			+ (if barRight > 0 then barRight + EDGE_GAP else padL)
		local most = gui.AbsolutePosition.X + size.X - padR - EDGE_GAP - middle
		local coinsPlate = topRight and topRight:FindFirstChild("Coins")
		if coinsPlate and coinsPlate:IsA("GuiObject") and coinsPlate.Visible then
			most = coinsPlate.AbsolutePosition.X - EDGE_GAP - middle
		end
		local k = math.clamp((most - least) / math.max(to - from, 1), 0.5, 1)
		local topFit = top:FindFirstChild("Fit")
		if k < 1 and topFit and topFit:IsA("UIScale") then
			topFit.Scale = sb * k
		end
		local low = least - from * k
		topX = math.clamp(0, low, math.max(low, most - to * k))
	end
	place(top, UDim2.new(0.5, topX, 0, padT))
	local box = confirmFrame and confirmFrame:FindFirstChild("Box")
	local u = box and box:FindFirstChild("Fit")
	if u and u:IsA("UIScale") then
		u.Scale = sb
	end
	task.defer(Ui.shrink, gui)
end
Ui.fit = fit

-- The right column at its side scale, unless its cards (an open Overview) would run into the strip: then just
-- small enough to stop above it. Runs again when the cards change height.
function Ui.fitRight()
	local rightFit = right:FindFirstChild("Fit")
	local layout = find(right, "Stack"):FindFirstChildOfClass("UIListLayout")
	if not (rightFit and rightFit:IsA("UIScale") and layout) then
		return
	end
	local want = Ui.sideScale
	local designH = layout.AbsoluteContentSize.Y / math.max(rightFit.Scale, 0.01)
	if designH > 1 and Ui.rightRoom > Ui.rightTop then
		want = math.min(want, (Ui.rightRoom - Ui.rightTop) / designH)
	end
	if math.abs(rightFit.Scale - want) > 0.002 then
		rightFit.Scale = want
	end
	-- the frame ends where the cards may: their foot lands on the room's foot (never lower than the template's)
	local h = math.min(1080, Ui.rightRoom / rightFit.Scale + 28)
	if math.abs(right.Size.Y.Offset - h) > 0.5 then
		right.Size = UDim2.new(right.Size.X, UDim.new(0, h))
	end
end

-- Text that runs past its box steps down until it fits (phones draw small text wider than its design size:
-- release test 2026-11-28, "Text goes off the screen on some phones like their container").
function Ui.shrink(root: Instance)
	if not isOpen then
		return
	end
	for _, d in root:GetDescendants() do
		if
			(d:IsA("TextLabel") or d:IsA("TextButton"))
			and d.Text ~= ""
			and not d.TextScaled
			and not d.TextWrapped
			and d.AutomaticSize == Enum.AutomaticSize.None
		then
			local base = d:GetAttribute("BaseTextSize")
			if typeof(base) ~= "number" then
				base = d.TextSize
				d:SetAttribute("BaseTextSize", base)
			end
			local size = base :: number
			d.TextSize = size
			while not d.TextFits and size > (base :: number) * 0.6 do
				size -= 1
				d.TextSize = size
			end
		end
	end
end

-- The columns come in from their edges, a beat apart (UI Theme v4 motion: Quint out, no overshoot).
local function entrance()
	UiMotion.slideIn(left, -90, 0, 0, 0.42)
	UiMotion.slideIn(right, 90, 0, 0.05, 0.42)
	UiMotion.slideIn(top, 0, -50, 0.03, 0.36)
	UiMotion.slideIn(find(gui, "TopRight") :: GuiObject, 0, -50, 0.06, 0.36)
	UiMotion.slideIn(bottom, 0, 70, 0.08, 0.4)
end

-- The wipe: two screens tall, run from one end to the other; `atCover` when it covers the screen.
local function runWipe(fromY: number, toY: number, time: number, atCover: () -> ())
	local w = wipe
	if not w then
		atCover()
		return
	end
	w.Visible = true
	w.Position = UDim2.new(0.5, 0, fromY, 0)
	local tw = TweenService:Create(
		w,
		TweenInfo.new(time, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut),
		{ Position = UDim2.new(0.5, 0, toY, 0) }
	)
	tw:Play()
	task.delay(time * 0.5, atCover)
	tw.Completed:Once(function(state: Enum.PlaybackState)
		if state == Enum.PlaybackState.Completed then
			w.Visible = false
		end
	end)
end

local function reveal(arg: any?)
	if stageFolder or dof then
		-- reopened during the close wipe: that close never concealed, so drop its stage first (it left a
		-- second blur in Lighting for good, a stage folder and a doubled render binding)
		RunService:UnbindFromRenderStep("LockerV3")
		for _, c in openConnections do
			c:Disconnect()
		end
		table.clear(openConnections)
		if dof then
			dof:Destroy()
			dof = nil
		end
		if stageFolder then
			stageFolder:Destroy()
			stageFolder = nil
		end
	end
	local folder = Instance.new("Folder")
	folder.Name = "LockerV3Stage"
	local c = PowerCardFace.clone()
	if c then
		c.Parent = folder
		card = c
		local _, sw = PowerCardFace.front(c)
		sweep = sw
		c:PivotTo(CFrame.new(0, -500, 0))
	end
	folder.Parent = workspace
	stageFolder = folder
	local d = Instance.new("DepthOfFieldEffect")
	d.Name = "LockerV3Focus"
	d.FarIntensity = 0.75
	d.NearIntensity = 0
	d.FocusDistance = 0.1
	d.InFocusRadius = 15
	d.Parent = Lighting
	dof = d
	RunService:BindToRenderStep("LockerV3", Enum.RenderPriority.Last.Value, onRender)
	gui.Enabled = true
	Ui.openZone = PlayZone.get(player)
	Ui.resetClose()
	fit()
	hideOthers()
	table.insert(openConnections, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit))
	local stackLayout = find(right, "Stack"):FindFirstChildOfClass("UIListLayout")
	local fitPending = false
	if stackLayout then
		table.insert(
			openConnections,
			stackLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
				fitPending = true -- coalesce layout events to one pass per frame
			end)
		)
	end
	table.insert(
		openConnections,
		RunService.Heartbeat:Connect(function()
			if fitPending then
				fitPending = false
				Ui.fitRight()
			end
			hideOthers() -- screens that come back on while the Locker is open (HUD refreshes)
		end)
	)
	-- `{ gun = id }` opens on that gun (the first-unlock callout, Controllers/OnboardingController)
	local focusGun = if typeof(arg) == "table" then (arg :: any).gun else nil
	selectedGun = if typeof(focusGun) == "string" and rows[focusGun]
		then focusGun
		else guns().primary
	Ui.offerGun = if typeof(arg) == "table"
			and (arg :: any).offer == true
			and typeof(focusGun) == "string"
		then focusGun
		else ""
	refreshCoins()
	setMode(if arg == "powers" then "powers" else "guns")
	entrance()
end

local function conceal()
	RunService:UnbindFromRenderStep("LockerV3")
	for _, c in openConnections do
		c:Disconnect()
	end
	table.clear(openConnections)
	Ui.offerGun = ""
	Ui.OnbHighlight.clear("Locker")
	for _, g in hiddenGuis do
		if g.Parent then
			g.Enabled = true
		end
	end
	table.clear(hiddenGuis)
	-- closed by a pad duel or the range starting: the lobby screens go to ArmedHide, not back on screen. Only
	-- when the zone changed while it was open: closed in the Range, the LOADOUT menu it came from reopens at once
	-- (LoadoutController), and a refresh here hid that screen under the Router's blur (owner 2026-11-28: "When I
	-- left the locker in the range on PC there was still a blur on my screen").
	if PlayZone.get(player) ~= Ui.openZone then
		ArmedHideController.refresh()
	end
	if dof then
		dof:Destroy()
		dof = nil
	end
	if stageFolder then
		stageFolder:Destroy()
		stageFolder = nil
	end
	current, card, sweep = nil, nil, nil
	Lock.model, Lock.breaking = nil, nil -- (gone with the stage folder)
	dragging = false
	gui.Enabled = false
	if confirmFrame then
		confirmFrame.Visible = false
	end
	local camera = workspace.CurrentCamera
	camera.FieldOfView = savedFov
	camera.CameraType = savedCamType or Enum.CameraType.Custom
	savedCamType = nil
end

local function open(arg: any?)
	if isOpen then
		return
	end
	isOpen = true
	passToken += 1
	local my = passToken
	UiSfx.cue("LockerIn")
	local camera = workspace.CurrentCamera
	if not savedCamType then
		savedCamType = camera.CameraType
		savedFov = camera.FieldOfView
	end
	if UiMotion.reduced() then
		reveal(arg)
		return
	end
	camera.CameraType = Enum.CameraType.Scriptable
	-- the camera lifts off (not in first person in the Range: the arms would float up with it)
	if PlayZone.get(player) ~= "Range" then
		TweenService:Create(
			camera,
			TweenInfo.new(RISE_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ CFrame = camera.CFrame * CFrame.new(0, RISE, 0) }
		):Play()
	end
	runWipe(-1, 2, WIPE_IN, function()
		if passToken == my and isOpen then
			reveal(arg)
		end
	end)
end

local function close()
	if not isOpen then
		return
	end
	isOpen = false
	passToken += 1
	local my = passToken
	UiSfx.cue("LockerOut")
	if UiMotion.reduced() then
		conceal()
		return
	end
	-- the columns leave toward their edges as the wipe comes down (Quad in, UI Theme v4 exit)
	for _, spec in { { left, -120, 0 }, { right, 120, 0 }, { top, 0, -80 }, { bottom, 0, 120 } } do
		local obj = spec[1] :: GuiObject
		UiMotion.out(obj, {
			Position = UiMotion.home(obj) + UDim2.fromOffset(spec[2] :: number, spec[3] :: number),
		})
	end
	runWipe(2, -1, WIPE_OUT, function()
		if passToken == my and not isOpen then
			conceal()
		end
	end)
end

-- build the lists from the templates ------------------------------------------------------------------------------------

local function buildGunRows()
	local list = find(left, "Guns.List") :: ScrollingFrame
	local ownedTpl = find(list, "RowOwned") :: GuiButton
	local lockedTpl = find(list, "RowLocked") :: GuiButton
	ownedTpl.Visible, lockedTpl.Visible = false, false
	-- The coin and its price share one right-aligned box sized to the drawn number (phones drew "3,500" wider than
	-- its 72 px box, into the coin: release test 2026-11-28).
	local coinArt, priceText = lockedTpl:FindFirstChild("Coin"), lockedTpl:FindFirstChild("Price")
	if coinArt and coinArt:IsA("GuiObject") and priceText and priceText:IsA("TextLabel") then
		local box = Instance.new("Frame")
		box.Name = "PriceBox"
		box.BackgroundTransparency = 1
		box.AnchorPoint = Vector2.new(1, 0.5)
		box.Position = UDim2.fromOffset(
			priceText.Position.X.Offset + priceText.Size.X.Offset,
			priceText.Position.Y.Offset + priceText.Size.Y.Offset / 2
		)
		box.Size = UDim2.fromOffset(0, coinArt.Size.Y.Offset)
		box.AutomaticSize = Enum.AutomaticSize.X
		local row = Instance.new("UIListLayout")
		row.FillDirection = Enum.FillDirection.Horizontal
		row.VerticalAlignment = Enum.VerticalAlignment.Center
		row.SortOrder = Enum.SortOrder.LayoutOrder
		row.Padding = UDim.new(0, 6)
		row.Parent = box
		coinArt.LayoutOrder = 1
		coinArt.Parent = box
		priceText.LayoutOrder = 2
		priceText.Size = UDim2.fromOffset(0, priceText.Size.Y.Offset)
		priceText.AutomaticSize = Enum.AutomaticSize.X
		priceText.Parent = box
		box.Parent = lockedTpl
	end
	-- A locked row reads locked at a glance (owner 2026-11-28, after RIVALS' list): the name greyed between two
	-- padlocks, in one row sized to the name.
	local lockArt, nameText = lockedTpl:FindFirstChild("Lock"), lockedTpl:FindFirstChild("Name")
	if lockArt and lockArt:IsA("ImageLabel") and nameText and nameText:IsA("TextLabel") then
		local nameRow = Instance.new("Frame")
		nameRow.Name = "NameRow"
		nameRow.BackgroundTransparency = 1
		nameRow.Position = UDim2.fromOffset(lockArt.Position.X.Offset, nameText.Position.Y.Offset)
		nameRow.Size = UDim2.fromOffset(0, nameText.Size.Y.Offset)
		nameRow.AutomaticSize = Enum.AutomaticSize.X
		local rowLayout = Instance.new("UIListLayout")
		rowLayout.FillDirection = Enum.FillDirection.Horizontal
		rowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
		rowLayout.SortOrder = Enum.SortOrder.LayoutOrder
		rowLayout.Padding = UDim.new(0, 7)
		rowLayout.Parent = nameRow
		local grey = Color3.fromHex("9AA1AD")
		-- the gun art steps aside a little for the first padlock
		local render = lockedTpl:FindFirstChild("Render")
		if render and render:IsA("GuiObject") then
			render.Size = UDim2.fromOffset(
				110,
				render.Size.Y.Offset * 110 / math.max(render.Size.X.Offset, 1)
			)
		end
		nameRow.Position = UDim2.fromOffset(136, nameText.Position.Y.Offset)
		lockArt.Image = Theme.ICON.Padlock
		lockArt.ScaleType = Enum.ScaleType.Fit
		lockArt.Size = UDim2.fromOffset(19, 19)
		lockArt.ImageColor3 = grey
		lockArt.LayoutOrder = 1
		lockArt.Parent = nameRow
		nameText.LayoutOrder = 2
		nameText.TextColor3 = grey
		nameText.TextSize = math.min(nameText.TextSize, 21)
		nameText.Size = UDim2.fromOffset(0, nameText.Size.Y.Offset)
		nameText.AutomaticSize = Enum.AutomaticSize.X
		nameText.Parent = nameRow
		local lockRight = lockArt:Clone()
		lockRight.Name = "LockRight"
		lockRight.LayoutOrder = 3
		lockRight.Parent = nameRow
		nameRow.Parent = lockedTpl
		-- the LOCKED line under it starts where the name now starts
		local sub = lockedTpl:FindFirstChild("Sub")
		if sub and sub:IsA("GuiObject") then
			sub.Position = UDim2.fromOffset(
				lockArt.Size.X.Offset + 7 + nameRow.Position.X.Offset,
				sub.Position.Y.Offset
			)
		end
	end
	local headP = list:FindFirstChild("HeadPRIMARY") :: GuiObject?
	local headS = list:FindFirstChild("HeadSECONDARY") :: GuiObject?
	local order = 0
	local g = guns()
	local function add(id: string)
		order += 1
		local owned = g.owned[id] == true
		local row = (if owned then ownedTpl else lockedTpl):Clone()
		row.Name = "Row" .. id
		row.LayoutOrder = order
		row.Visible = true
		row:SetAttribute("Gun", id)
		row:SetAttribute("BuiltOwned", owned)
		set(row, "Render", "Image", Theme.GUN[id] or "")
		local rowName = row:FindFirstChild("Name", true) -- (a locked row's sits in its NameRow)
		if rowName and rowName:IsA("TextLabel") then
			rowName.Text = string.upper(gunName(id))
		end
		if owned then
			local lv = row:FindFirstChild("Level")
			if lv and lv:IsA("GuiObject") then
				lv.Visible = false -- weapon levels: build order step 3
			end
		else
			local price = row:FindFirstChild("Price", true)
			if price and price:IsA("TextLabel") then
				price.Text = commas(GunLoadout.price(id) or 0)
			end
		end
		-- a row dips under the press and grows a touch on hover, from its centre (rows sit in a layout)
		local rowPop = Instance.new("UIScale")
		rowPop.Name = "Pop"
		rowPop.Parent = row
		UiMotion.button(row, rowPop, function()
			if mode == "knife" then
				setMode("guns")
			end
			selectGun(id)
		end, { hover = 1.015 })
		hoverTint(row)
		row.Parent = list
		rows[id] = row
	end
	if headP then
		order += 1
		headP.LayoutOrder = order
	end
	for _, id in LoadoutConfig.PRIMARIES do
		add(id)
	end
	if headS then
		order += 1
		headS.LayoutOrder = order
	end
	for _, id in LoadoutConfig.SECONDARIES do
		add(id)
	end
end

-- Rows keep the template they were built with: a change in ownership (an unlock, the save landing) rebuilds them.
function rebuildGunRows()
	for _, row in rows do
		row:Destroy()
	end
	table.clear(rows)
	buildGunRows()
end

local tilesFor = "" -- the owned set the tiles were built for
local function buildTiles()
	local m = mods()
	-- A tile only shows owned or locked: an equip or any other save change keeps the grid (code audit 2026-11-27:
	-- it was rebuilt, ~20 tiles cloned, on every change while POWERS was open).
	local ownedIds: { string } = {}
	for id, on in m.owned do
		if on then
			table.insert(ownedIds, id)
		end
	end
	table.sort(ownedIds)
	local key = table.concat(ownedIds, ",")
	if key == tilesFor and next(tiles) ~= nil then
		return
	end
	tilesFor = key
	local grid = find(left, "Powers.List.Grid")
	local ownedTpl = find(grid, "TileOwned") :: GuiButton
	local lockedTpl = find(grid, "TileLocked") :: GuiButton
	ownedTpl.Visible, lockedTpl.Visible = false, false
	for _, t in tiles do
		t:Destroy()
	end
	table.clear(tiles)
	for i, id in ModsConfig.ORDER do
		local def = Mods.def(id)
		if not def or not Mods.isBuilt(id) then
			continue
		end
		local owned = m.owned[id] == true or def.free == true
		local roleColor = Theme.ROLE[def.role] or WHITE
		local t = (if owned then ownedTpl else lockedTpl):Clone()
		t.Name = "Tile" .. id
		t.LayoutOrder = i
		t.Visible = true
		set(t, "Art", "Image", Theme.CARD_ART[id] or "")
		set(t, "Name", "Text", string.upper(def.name))
		if owned then
			set(t, "Band", "BackgroundColor3", roleColor)
			set(t, "Sub", "Text", string.upper(def.role))
			set(t, "Sub", "TextColor3", roleColor)
			local lv = t:FindFirstChild("Level")
			if lv and lv:IsA("GuiObject") then
				lv.Visible = false -- power levels: build order step 3
			end
		end
		t.Activated:Connect(function()
			selectPower(id, true)
		end)
		hoverTint(t)
		t.Parent = grid
		tiles[id] = t
	end
end

-- the unlock confirmation -----------------------------------------------------------------------------------------------

local function hideConfirm()
	local c = confirmFrame
	if not c or not c.Visible then
		return
	end
	local shade = find(c, "Shade") :: GuiObject
	local pop = find(c, "Box.Body.Pop") :: UIScale
	-- a controller's selection goes back to the UNLOCK button behind it
	c.SelectionGroup = false
	local selected = GuiService.SelectedObject
	if selected and selected:IsDescendantOf(c) then
		local buy = confirmReturn
		GuiService.SelectedObject = if buy and buy.Visible then buy else nil
	end
	UiMotion.out(shade, { BackgroundTransparency = 1 }, 0.14)
	UiMotion.out(pop, { Scale = 0.92 }, 0.14).Completed:Once(function()
		if confirmFrame == c and not c:GetAttribute("Opening") then
			c.Visible = false
		end
	end)
	c:SetAttribute("Opening", false)
end

local function showConfirm(id: string, levelPrice: number?)
	local c = confirmFrame
	if not c then
		return
	end
	local price = levelPrice or GunLoadout.price(id) or 0
	confirmGun = id
	Confirm.kind = if levelPrice then "level" else "unlock"
	Confirm.price = price
	local body = find(c, "Box.Body")
	if levelPrice then
		local level = GunLevels.levelOf(player, id)
		local category = GunLevels.category(level + 1)
		set(body, "Title", "Text", `LEVEL UP {string.upper(gunName(id))}?`)
		set(
			body,
			"Sub",
			"Text",
			string.format(
				"LV %d → %d  ·  +%.1f%% %s  ·  %s coins left",
				level,
				level + 1,
				if category then GunLevels.stepSize(category) * 100 else 0,
				if category then (GunLevelsConfig.LABELS :: any)[category] else "",
				commas(coins() - price)
			)
		)
	else
		set(body, "Title", "Text", `UNLOCK {string.upper(gunName(id))}?`)
		set(body, "Sub", "Text", `You'll have {commas(coins() - price)} coins left`)
	end
	set(body, "Render", "Image", Theme.GUN[id] or "")
	set(body, "Price.Amount", "Text", commas(price))
	local okLabel = find(body, "Ok"):FindFirstChild("Label")
	if okLabel and okLabel:IsA("TextLabel") then
		if okLabel:GetAttribute("Words") == nil then
			okLabel:SetAttribute("Words", okLabel.Text) -- the template's own word for an unlock
		end
		local words = okLabel:GetAttribute("Words")
		okLabel.Text = if levelPrice
			then "LEVEL UP"
			elseif typeof(words) == "string" then words
			else okLabel.Text
	end
	c:SetAttribute("Opening", true)
	c.Visible = true
	-- a controller's selection stays inside the window and starts on UNLOCK
	c.SelectionGroup = true
	for _, side in { "Up", "Down", "Left", "Right" } do
		(c :: any)["SelectionBehavior" .. side] = Enum.SelectionBehavior.Stop
	end
	if InputMode.gamepad() then
		GuiService.SelectedObject = find(body, "Ok") :: GuiObject
	end
	local shade = find(c, "Shade") :: GuiObject
	local pop = find(body, "Pop") :: UIScale
	shade.BackgroundTransparency = 1
	pop.Scale = 0.9
	UiMotion.tween(shade, 0.2, { BackgroundTransparency = 0.45 })
	UiMotion.tween(pop, 0.26, { Scale = 1 })
	task.delay(0.3, function()
		c:SetAttribute("Opening", false)
	end)
end

-- requests -----------------------------------------------------------------------------------------------------------------

local function requestGun(action: string, id: string, price: number?)
	if gunBusy then
		return
	end
	gunBusy = true
	LobbyNet.event("LockerGunRequest"):FireServer(action, id, price)
	task.delay(5, function()
		gunBusy = false -- a reply that never came never locks the buttons
	end)
end

local REASONS: { [string]: string } = {
	coins = "Not enough coins",
	busy = "Not now: a match is starting",
	loading = "Still loading your save",
	slow = "Too fast, try again",
	notOwned = "You don't own that gun yet",
	owned = "Already yours",
	price = "The price changed, check it again",
	maxed = `Coins level a gun up to LV {GunLevelsConfig.COIN.maxLevel}`,
}

local function onGunReply(
	action: unknown,
	id: unknown,
	ok: unknown,
	reason: unknown,
	reward: unknown
)
	gunBusy = false
	if not isOpen then
		return
	end
	if ok == true then
		if action == "unlock" then
			UiSfx.cue("Purchase")
			if id == selectedGun then
				Lock.breakIt() -- the chains break off the gun you just bought
			end
			rebuildGunRows()
			say(`{string.upper(gunName(if typeof(id) == "string" then id else ""))} UNLOCKED`)
		elseif action == "level" and typeof(id) == "string" then
			UiSfx.cue("Purchase")
			-- a milestone this coin level reached pays its coins (Shared/LevelRewards; the server sends what it paid)
			local paidCoins = if typeof(reward) == "table"
					and typeof((reward :: any).coins) == "number"
				then math.floor((reward :: any).coins)
				else 0
			say(
				`{string.upper(gunName(id))} · LV {GunLevels.levelOf(player, id)}`
					.. (if paidCoins > 0 then `  ·  +{commas(paidCoins)} COINS` else "")
			)
			local levelCard = ownedPanel:FindFirstChild("Level")
			local number = levelCard and levelCard:FindFirstChild("Number")
			if number and number:IsA("GuiObject") then
				UiMotion.slideIn(number, 0, 10, 0, 0.24) -- the new number drops in
			end
		end
		refreshGunRows()
		refreshGunPanel()
	elseif reason ~= "same" then
		say(
			REASONS[if typeof(reason) == "string" then reason else ""]
				or "Couldn't save that, try again"
		)
	end
end

-- init -------------------------------------------------------------------------------------------------------------------------

function LockerV3Controller.start()
	if not LobbyConfig.LOCKER_V3 then
		return
	end
	-- The screen lives in PlayerScripts.UI.Lobby (2026-11-27: was StarterGui, which also copied it into every
	-- match server) and Shared/UiRoot mounts it on lobby servers only.
	local g = player:WaitForChild("PlayerGui"):WaitForChild("LockerV3", 20)
	if not (g and g:IsA("ScreenGui")) then
		warn(
			"[LockerV3] UI.Lobby.LockerV3 missing (tools/studio/BuildLockerV3.luau + PromoteLockerV3.luau)"
		)
		return
	end
	gui = g
	gui.Enabled = false
	gui.ResetOnSpawn = false
	-- A closed Locker stays off (the LobbyKit pages' rule). TRY IN THE RANGE closes it and travels at once, so
	-- ArmedHideController took the screen mid-close wipe and turned it back on in the lobby with the Locker closed:
	-- the panels over the lobby HUD with no room or camera (release check 2026-11-27).
	gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		if gui.Enabled and not isOpen then
			gui.Enabled = false
		end
	end)
	-- fit() owns this screen's "Fit" scales (Shared/UiLayout leaves CustomFit ones alone)
	for _, d in gui:GetDescendants() do
		if d:IsA("UIScale") and d.Name == "Fit" then
			d:SetAttribute("CustomFit", true)
		end
	end
	left = find(gui, "Left") :: Frame
	right = find(gui, "Right") :: Frame
	top = find(gui, "Top") :: Frame
	bottom = find(gui, "Bottom") :: Frame
	center = find(gui, "Center") :: Frame
	local stack = find(right, "Stack")
	ownedPanel = find(stack, "GunOwned") :: Frame
	lockedPanel = find(stack, "GunLocked") :: Frame
	powerPanel = find(stack, "Power") :: Frame
	overviewCard = find(ownedPanel, "Overview") :: Frame
	lockPlate = find(center, "Lock") :: Frame
	skinStrip = find(bottom, "Skins") :: ScrollingFrame
	skinStrip.Visible = false
	-- a long strip starts at its left end (centred, a scrolling list opens in its middle)
	local stripLayout = skinStrip:FindFirstChildOfClass("UIListLayout")
	if stripLayout then
		stripLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	end
	local t = bottom:FindFirstChild("Toast")
	toast = if t and t:IsA("TextLabel") then t else nil
	if toast then
		toast.Visible = false
		-- the preview line over the strip (Ui.preview): the toast's look, steady, with a red NOT OWNED
		local note = toast:Clone()
		note.Name = "PreviewNote"
		note.RichText = true
		note.TextSize = 20
		note.TextTransparency = 0 -- (the template rests faded out)
		note:SetAttribute("At", nil)
		note.Parent = bottom
		Ui.note = note
	end
	-- BACK and a search box over the open strip (owner 2026-11-28, after RIVALS' skin row): a dark chunky BACK
	-- (the tabs' plate) and a field on the tiles' plate. fit() sizes the bar to the strip.
	local stripBar = Instance.new("Frame")
	stripBar.Name = "StripBar"
	stripBar.BackgroundTransparency = 1
	stripBar.AnchorPoint = Vector2.new(0.5, 1)
	stripBar.Size = UDim2.fromOffset(1060, 44)
	stripBar.Position = UDim2.new(0.5, 0, 0, -106)
	stripBar.Visible = false
	local back = (find(top, "Tabs.TabGUNS") :: GuiButton):Clone()
	back.Name = "Back"
	back:SetAttribute("Tab", nil)
	back:SetAttribute("Juiced", nil)
	local oldPop = back:FindFirstChild("Pop")
	if oldPop then
		oldPop:Destroy()
	end
	back.AnchorPoint = Vector2.zero
	back.Position = UDim2.fromOffset(0, 0)
	back.Size = UDim2.fromOffset(128, 44)
	paint(back, DARK, "BACK", false)
	local backLabel = back:FindFirstChild("Label")
	if backLabel and backLabel:IsA("TextLabel") then
		backLabel.TextSize = 20
	end
	back.Parent = stripBar
	juice(back)
	back.Activated:Connect(function()
		UiSfx.play("Back")
		setStripMode("none")
	end)
	local field = (find(skinStrip, "Template.Bg") :: ImageLabel):Clone()
	field.Name = "Search"
	field.Position = UDim2.fromOffset(140, 0)
	field.Size = UDim2.fromOffset(340, 44)
	field.ImageColor3 = PANEL
	field.ImageTransparency = 0.15
	local box = Instance.new("TextBox")
	box.Name = "Box"
	box.BackgroundTransparency = 1
	box.Position = UDim2.fromOffset(18, 0)
	box.Size = UDim2.new(1, -30, 1, 0)
	box.ClearTextOnFocus = false
	box.Text = ""
	box.PlaceholderText = "Search skins"
	box.PlaceholderColor3 = Color3.fromHex("A9B2BF")
	box.TextColor3 = Color3.fromHex("F4F6F9")
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.TextSize = 18
	if backLabel and backLabel:IsA("TextLabel") then
		box.FontFace = backLabel.FontFace
	end
	box.Parent = field
	field.Parent = stripBar
	box:GetPropertyChangedSignal("Text"):Connect(function()
		Strip.query = box.Text
		Strip.restyle()
	end)
	stripBar.Parent = bottom
	Strip.bar = stripBar
	Strip.search = box
	-- One click out, always in the same place (owner 2026-11-28: "Should be an easy one click out of the locker
	-- somewhere"): the lobby's round close button right of the coins. Back / B still step out of the strip first.
	local topRight = find(gui, "TopRight") :: Frame
	topRight.Size = UDim2.fromOffset(372, topRight.Size.Y.Offset)
	local coinsPlate = find(topRight, "Coins") :: GuiObject
	local closeButton = CloseButton.make(topRight, Vector2.zero, 58)
	-- `d` design px across, right of the coins (fit() makes it at least 46 screen px on a phone)
	function Ui.sizeClose(d: number)
		local coinsRight = coinsPlate.Position.X.Offset + coinsPlate.Size.X.Offset
		topRight.Size =
			UDim2.fromOffset(math.ceil(coinsRight + 14 + d + 22), topRight.Size.Y.Offset)
		closeButton.Size = UDim2.fromOffset(d, d)
		closeButton.Position = UDim2.fromOffset(
			coinsRight + 14 + d / 2,
			coinsPlate.Position.Y.Offset + coinsPlate.Size.Y.Offset / 2
		)
		local glyph = closeButton:FindFirstChild("Glyph")
		if glyph and glyph:IsA("GuiObject") then
			glyph.Size = UDim2.fromOffset(d * 0.42, d * 0.42)
			for _, bar in glyph:GetChildren() do
				if bar:IsA("GuiObject") then
					bar.Size = UDim2.fromOffset(d * 0.42, math.max(4, math.floor(d * 0.07 + 0.5)))
				end
			end
		end
	end
	Ui.sizeClose(58)
	Ui.resetClose = CloseButton.hook(closeButton, function()
		UiSfx.play("Back")
		Router.close()
	end)
	skinStrip.Position = UDim2.new(0.5, 0, 0, 30) -- above the round buttons, over the drag hint (hidden while open)

	-- not built yet (build order step 3): levels, contracts, statistics, power previews; charms and kill FX
	for _, path in
		{
			"Actions.Contracts",
			"Actions.Statistics",
		}
	do
		set(ownedPanel, path, "Visible", false)
	end
	for _, panel in { ownedPanel, lockedPanel, powerPanel } do
		set(panel, "Details.Favorite", "Visible", false) -- favourites: not built
	end
	set(powerPanel, "Level", "Visible", false)
	set(powerPanel, "Actions", "Visible", false)
	set(bottom, "GunBar.Charm", "Visible", true)
	set(bottom, "GunBar.KillFx", "Visible", false)
	-- three round buttons on Guns (Back, Skin, Charm) centred in Bottom
	set(bottom, "GunBar", "Position", CHARM_GUNBAR_POS)
	set(ownedPanel, "Actions.OverviewRow.Sub", "Text", "Damage, fire rate, handling")
	set(lockedPanel, "Actions.OverviewRow.Sub", "Text", "Damage, fire rate, handling")
	-- A locked gun (owner 2026-11-28, after RIVALS' locked weapon page): its name, a few short lines and UNLOCK.
	-- No stats, no free trial row.
	set(lockedPanel, "Actions", "Visible", false)
	set(lockedPanel, "Unlock.Try", "Visible", false)
	local unlockCard = find(lockedPanel, "Unlock") :: Frame
	unlockCard.Size = UDim2.fromOffset(unlockCard.Size.X.Offset, 88)
	-- The first gun offer: the gun's own UNLOCK row (its price, the coins top right) with a gold pulse, and the
	-- second row (the retired free trial) as KEEP <the gun they have>. Another locked gun has its UNLOCK only.
	Ui.refreshOffer = function(id: string, owned: boolean)
		if owned and id == Ui.offerGun then
			Ui.offerGun = "" -- bought
		end
		local on = not owned and Ui.offerGun ~= "" and id == Ui.offerGun
		set(lockedPanel, "Unlock.Try", "Visible", on)
		unlockCard.Size = UDim2.fromOffset(unlockCard.Size.X.Offset, if on then 160 else 88)
		if on then
			local mine = gunName(guns().primary)
			set(lockedPanel, "Unlock.Try.Title", "Text", `Keep {mine}`)
			set(lockedPanel, "Unlock.Try.Sub", "Text", "Save your coins for later")
			set(lockedPanel, "Unlock.Try.Button.Label", "Text", "KEEP")
			set(lockedPanel, "Unlock.Try.Button.Icon", "Visible", false) -- (the trial's target)
			Ui.OnbHighlight.focus(
				"Locker",
				find(lockedPanel, "Unlock.Buy.Button") :: GuiObject,
				{ stroke = false, scale = 1.05 }
			)
		else
			Ui.OnbHighlight.clear("Locker")
		end
	end
	local lockedDetails = find(lockedPanel, "Details") :: Frame
	local lockedBlurb = label(lockedDetails, "Blurb")
	lockedBlurb.TextWrapped = true
	lockedBlurb.TextYAlignment = Enum.TextYAlignment.Top
	lockedBlurb.LineHeight = 1.15
	lockedBlurb.AutomaticSize = Enum.AutomaticSize.Y
	lockedBlurb.Size = UDim2.fromOffset(lockedBlurb.Size.X.Offset, 20)
	lockedDetails.AutomaticSize = Enum.AutomaticSize.Y
	local blurbPad = Instance.new("UIPadding") -- (on the text, so the card's plate still reaches its foot)
	blurbPad.PaddingBottom = UDim.new(0, 18)
	blurbPad.Parent = lockedBlurb
	local actions = find(ownedPanel, "Actions") :: Frame
	actions.Size = UDim2.fromOffset(actions.Size.X.Offset, 88)
	set(actions, "OverviewRow", "Position", UDim2.fromOffset(0, 8))
	local overviewLine = find(actions, "OverviewRow"):FindFirstChild("Line")
	if overviewLine and overviewLine:IsA("GuiObject") then
		overviewLine.Visible = false
	end

	buildGunRows()
	buildTiles()

	Router.register("Locker", {
		open = open,
		close = close,
		screen = "LockerV3",
		clear = true,
		-- B closes the confirm window, then the skin strip, before the Locker
		back = function(): boolean
			local cf = confirmFrame
			if cf and cf.Visible then
				hideConfirm()
				return true
			elseif stripMode ~= "none" then
				setStripMode("none")
				return true
			end
			return false
		end,
	})

	-- the wipe (above everything, two screens tall, soft top and bottom edges; Locker v4's)
	local wipeGui = Instance.new("ScreenGui")
	wipeGui.Name = "LockerV3Wipe"
	wipeGui:SetAttribute("LobbyGui", true) -- the match client never clears it (src/client init)
	wipeGui:SetAttribute("KeepWithLocker", true)
	wipeGui.ResetOnSpawn = false
	wipeGui.IgnoreGuiInset = true
	wipeGui.ScreenInsets = Enum.ScreenInsets.None
	wipeGui.DisplayOrder = 60
	local w = Instance.new("Frame")
	w.Name = "Wipe"
	w.AnchorPoint = Vector2.new(0.5, 0.5)
	w.Size = UDim2.fromScale(1, 2)
	w.BackgroundColor3 = Color3.fromHex("121215")
	w.BorderSizePixel = 0
	w.Visible = false
	local edge = Instance.new("UIGradient")
	edge.Rotation = 90
	edge.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.1, 0),
		NumberSequenceKeypoint.new(0.9, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	edge.Parent = w
	w.Parent = wipeGui
	wipeGui.Parent = player.PlayerGui
	wipe = w

	-- hover / press on every chunky and round button
	for _, path in
		{
			"Right.Stack.GunOwned.Equip.Button",
			"Right.Stack.GunOwned.Actions.OverviewRow.Button",
			"Right.Stack.GunLocked.Unlock.Buy.Button",
			"Right.Stack.GunLocked.Unlock.Try.Button",
			"Right.Stack.GunLocked.Actions.OverviewRow.Button",
			"Right.Stack.Power.DeckButton.Button",
			"Bottom.GunBar.Back.Button",
			"Bottom.GunBar.Skin.Button",
			"Bottom.GunBar.Charm.Button",
			"Bottom.PowerBar.Back.Button",
			"Bottom.PowerBar.Flip.Button",
		}
	do
		juice(find(gui, path) :: GuiButton)
	end
	for _, b in find(top, "Tabs"):GetChildren() do
		if b:IsA("GuiButton") then
			juice(b)
		end
	end

	-- tabs
	for _, b in find(top, "Tabs"):GetChildren() do
		if b:IsA("GuiButton") then
			b.Activated:Connect(function()
				local tab = b:GetAttribute("Tab")
				setMode(
					if tab == "POWERS" then "powers" elseif tab == "KNIFE" then "knife" else "guns"
				)
			end)
		end
	end
	-- EQUIP / UNLOCK / TRY
	onPress(ownedPanel, "Equip.Button", function()
		local g2 = guns()
		if Ui.previewText ~= "" then
			say("Previewing something you don't own yet")
			return
		end
		if
			mode == "guns"
			and g2.owned[selectedGun]
			and selectedGun ~= g2.primary
			and selectedGun ~= g2.secondary
		then
			requestGun("equip", selectedGun)
		end
	end)
	onPress(lockedPanel, "Unlock.Buy.Button", function()
		local price = GunLoadout.price(selectedGun)
		if price and coins() < price then
			say(REASONS.coins)
			return
		end
		confirmReturn = find(lockedPanel, "Unlock.Buy.Button") :: GuiObject
		showConfirm(selectedGun)
	end)
	-- LEVEL UP with coins (the Level card), after the confirm window
	local levelRow = find(ownedPanel, "Level"):FindFirstChild("LevelUp")
	if levelRow then
		local levelButton = find(levelRow, "Button") :: GuiButton
		juice(levelButton)
		levelButton.Activated:Connect(function()
			local price = GunLevels.coinPrice(GunLevels.read(player)[selectedGun] or 0)
			if mode ~= "guns" or not guns().owned[selectedGun] or not price then
				return
			end
			if coins() < price then
				say(REASONS.coins)
				return
			end
			confirmReturn = levelButton
			showConfirm(selectedGun, price)
		end)
	end
	onPress(lockedPanel, "Unlock.Try.Button", function()
		if Ui.offerGun ~= "" then
			-- the first gun offer turned down: the gun they have stays, and PLAY is next
			Ui.offerGun = ""
			LobbyNet.event("OnboardingRequest"):FireServer("keepGun")
			Router.close()
			return
		end
		-- straight to the Range behind its loading card (LobbyServer RangeService checks the zone)
		Router.close()
		RangeTransition.travel()
	end)
	-- the confirm window
	local c = gui:FindFirstChild("Confirm")
	if c and c:IsA("Frame") then
		confirmFrame = c
		c.Visible = false
		confirmReturn = find(lockedPanel, "Unlock.Buy.Button") :: GuiObject
		local shadeHit = find(c, "Shade")
		if shadeHit:IsA("GuiObject") then
			shadeHit.Selectable = false -- a tap-outside catcher, not a stop for the D-pad
		end
		onPress(c, "Box.Body.Ok", function()
			hideConfirm()
			if confirmGun ~= "" then
				if Confirm.kind == "level" then
					requestGun("level", confirmGun, Confirm.price)
				else
					requestGun("unlock", confirmGun)
				end
			end
		end)
		onPress(c, "Box.Body.Cancel", hideConfirm)
		onPress(c, "Shade", hideConfirm)
		for _, name in { "Ok", "Cancel" } do
			juice(find(c, "Box.Body." .. name) :: GuiButton)
		end
	end
	-- Overview opens / closes its bars (owned and locked panels share one Overview, on the owned panel)
	for _, panel in { ownedPanel, lockedPanel } do
		onPress(panel, "Actions.OverviewRow.Button", function()
			local o = overviewCard :: Frame
			o.Visible = not o.Visible
		end)
	end
	-- the deck
	onPress(powerPanel, "DeckButton.Button", function()
		local m = mods()
		local id = selectedPower
		if not m.owned[id] then
			-- a locked power: straight to the power cases in the Shop
			Router.close()
			Router.open("Shop", "CASES")
			return
		end
		if modBusy then
			return
		end
		local equip = not m.equipped[id]
		if equip and not ModLoadout.canEquip(m, id) then
			say("Your deck is full")
			return
		elseif not equip and not ModLoadout.canUnequip(m, id) then
			say(`Keep at least {ModsConfig.DECK_MIN} powers in your deck`)
			return
		end
		modBusy = true
		LobbyNet.event("LockerModRequest"):FireServer(id, equip)
	end)
	LobbyNet.event("LockerModRequest").OnClientEvent:Connect(function(saved: unknown)
		modBusy = false
		if saved ~= true and isOpen then
			say("Couldn't save your deck, try again")
		end
	end)
	LobbyNet.event("LockerGunRequest").OnClientEvent:Connect(onGunReply)
	-- the bottom bar
	for _, path in { "GunBar.Back.Button", "PowerBar.Back.Button" } do
		onPress(bottom, path, function()
			if stripMode ~= "none" then
				setStripMode("none")
			else
				Router.close()
			end
		end)
	end
	-- every gun's skins and charms can be browsed, locked or not (owner 2026-11-28: "Should be able to see skins and
	-- charms for weapons you don't have unlocked, just to see it"); only an owned gun equips them
	onPress(bottom, "GunBar.Skin.Button", function()
		if mode ~= "powers" then
			setStripMode(if stripMode == "skins" then "none" else "skins")
		end
	end)
	onPress(bottom, "GunBar.Charm.Button", function()
		if mode == "guns" then
			setStripMode(if stripMode == "charms" then "none" else "charms")
		end
	end)
	onPress(bottom, "PowerBar.Flip.Button", function()
		targetYaw += math.pi
	end)

	-- live data: the save's guns / deck / skins / charms / coins
	local function onData()
		if not isOpen then
			return
		end
		if mode == "powers" then
			buildTiles()
			refreshDeck()
			refreshPowerPanel()
		else
			refreshGunRows()
			if mode == "guns" then
				local eq = equippedCharm(selectedGun)
				if (eq or "") ~= previewCharm and stripMode ~= "charms" then
					previewCharm = eq or ""
					showGun(
						selectedGun,
						previewLine,
						not guns().owned[selectedGun] and stripMode == "none",
						previewCharm
					)
				end
			end
			refreshStrip()
		end
	end
	task.spawn(function()
		for _, name in
			{
				PlayerData.GUNS,
				PlayerData.MODS,
				PlayerData.SKINS,
				PlayerData.CHARMS,
				GunLevels.REPLICA,
			}
		do
			local v = player:WaitForChild(name, 60)
			if v and v:IsA("StringValue") then
				v.Changed:Connect(onData)
			end
		end
	end)
	LobbyNet.event("LockerRequest").OnClientEvent
		:Connect(
			function(act: unknown, gunId: unknown, _cid: unknown, ok: unknown, movedFrom: unknown)
				if not isOpen or act ~= "charm" or ok ~= true then
					return
				end
				if typeof(movedFrom) == "string" and movedFrom ~= "" then
					say(`MOVED CHARM FROM {string.upper(gunName(movedFrom))}`)
				elseif typeof(gunId) == "string" and gunId == selectedGun then
					UiSfx.claim()
				end
			end
		)
	StateValues.changed(player, "Coins"):Connect(function()
		if isOpen then
			refreshCoins()
			if mode ~= "powers" then
				refreshGunPanel() -- the unlock card's "you need N more coins"
			end
		end
	end)
	Locker.observe(player, function()
		if isOpen then
			refreshStrip() -- an equip: the check moves, the tiles stay
		end
	end)
	SkinStore.arrived:Connect(function(line: string, name: string)
		if
			isOpen
			and mode ~= "powers"
			and line == previewLine
			and name == SkinStore.modelName(selectedGun, line)
		then
			showGun(
				selectedGun,
				line,
				mode == "guns" and not guns().owned[selectedGun],
				previewCharm
			)
		end
	end)
	-- turning: grab the stage (anywhere off the panels) and drag
	local dragZone = find(gui, "DragZone") :: GuiButton
	-- One pointer turns it: the mouse, or the first finger down (a second finger, e.g. a pinch or a tap
	-- on a button, doesn't make the card jump between the two fingers).
	local dragTouch: InputObject? = nil
	local function settle()
		dragging = false
		dragTouch = nil
		targetPitch = 0
		local step = if mode == "powers" then math.pi else 2 * math.pi -- a card settles on its nearer face
		targetYaw = math.round(targetYaw / step) * step
	end
	dragZone.InputBegan:Connect(function(input: InputObject)
		if dragging then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = true
		elseif input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragTouch = input
		else
			return
		end
		lastPos = Vector2.new(input.Position.X, input.Position.Y)
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if not (isOpen and dragging) then
			return
		end
		local follows = if dragTouch
			then input == dragTouch
			else input.UserInputType == Enum.UserInputType.MouseMovement
		if follows then
			local p = Vector2.new(input.Position.X, input.Position.Y)
			local d = p - lastPos
			lastPos = p
			targetYaw += d.X * DRAG_YAW
			targetPitch = math.clamp(targetPitch + d.Y * DRAG_PITCH, math.rad(-40), math.rad(40))
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if not dragging then
			return
		end
		if
			(dragTouch and input == dragTouch)
			or (not dragTouch and input.UserInputType == Enum.UserInputType.MouseButton1)
		then
			settle()
		end
	end)
	-- a controller: the right stick turns the stage (the left stick and D-pad move the selection)
	local stickTurning = false
	RunService.Heartbeat:Connect(function(dt: number)
		if
			not isOpen
			or dragging
			or not UserInputService:GetGamepadConnected(Enum.UserInputType.Gamepad1)
		then
			return
		end
		local stick = Vector2.zero
		for _, s in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
			if s.KeyCode == Enum.KeyCode.Thumbstick2 then
				stick = Vector2.new(s.Position.X, s.Position.Y)
			end
		end
		if stick.Magnitude > STICK_DEAD then
			stickTurning = true
			targetYaw += stick.X * STICK_YAW * dt
			targetPitch = math.clamp(-stick.Y * math.rad(40), math.rad(-40), math.rad(40))
		elseif stickTurning then
			stickTurning = false
			settle()
		end
	end)
end

function LockerV3Controller.isOpen(): boolean
	return isOpen
end

return LockerV3Controller
