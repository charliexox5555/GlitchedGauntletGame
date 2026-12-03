--!strict
-- Numbers for how the saved settings change the game on each client
-- (Shared/SettingsApply, vault/02 Art/UI Settings.md → Wiring the settings).

local function hex(h: string): Color3
	return Color3.fromHex(h)
end

local SettingsApply = {}

-- CAMERA -----------------------------------------------------------------------
-- The sensitivity slider (1-100) that leaves the camera untouched; 100 = twice
-- as fast, 1 = a fiftieth.
SettingsApply.SENS_NEUTRAL = 50
-- The camera module's pitch limit (radians): a scaled turn never passes it.
SettingsApply.PITCH_LIMIT = math.rad(80)
-- Turns smaller than this (radians) are the camera module settling, not input.
SettingsApply.TURN_EPSILON = 1e-6
-- A frame's turn bigger than this (radians) is a camera reset (a menu handed
-- the camera back), not input: left alone.
SettingsApply.TURN_RESET = 1.2
-- Studs from Camera.Focus past which the camera orbits (third person) instead
-- of turning in place (first person).
SettingsApply.ORBIT_MIN = 1
-- TOUCH LOOK (vault/02 Art/UI Mobile Controls.md -> Aim pass 2026-11-28). Roblox's touch camera turns 1 degree per
-- pixel (0.66 up and down) whatever the zoom: one pixel of thumb is wider than a head at 40 studs, and aiming down
-- sights never slowed it (the mouse gets Camera FOV scaling, touch didn't).
SettingsApply.TOUCH_LOOK = {
	-- Aimed in, the turn scales with the view: x tan(aimed FOV / 2) / tan(base FOV / 2), the mouse's rule...
	zoomMin = 0.45, -- ...never under this (a scope has WHILE SCOPED on top)
	-- FINE AIM (Settings): slow swipes turn finer. `fine` at `slow` degrees a second and under, rising to 1 (Roblox's
	-- own speed) at `fast` and over, so a flick turns as far as ever.
	fine = 0.55,
	slow = 35,
	fast = 220,
	-- The swipe's speed is read over about this long (seconds): one frame's reading jumped with uneven touch
	-- deliveries, and the gain with it (35-220 degrees a second is 0.6-3.7 px a frame).
	smooth = 0.045,
	rest = 0.12, -- seconds with no turn before a swipe's speed starts over
	-- WHILE SCOPED on touch, x this: 45% under the zoom's own 0.45 turned a scope 0.2 degrees a pixel at best, over
	-- half a phone's width for a quarter turn (2026-11-29).
	scope = 1.5,
}
-- Viewmodel FOV: studs the gun moves along the line of sight per 100 % away
-- from 100 % (80 % = 0.35 studs back, smaller; 120 % = 0.35 closer).
SettingsApply.VIEWMODEL_DEPTH = 1.75

-- AUDIO ----------------------------------------------------------------------
-- The volume sliders (0-100 %) set these SoundGroups under SoundService:
--   * Combat (AudioController's mix bus: guns, hits, foley, ambience) and
--     SFX_GROUP (every other sound with no group: the world, footsteps,
--     abilities, cases): MASTER x SOUND EFFECTS, on top of the bus's own level;
--   * MUSIC_GROUP (the lobby music, the win song): MASTER x MUSIC;
--   * UiSfx (menu sounds): MASTER (UI SOUNDS turns them off).
SettingsApply.SFX_GROUP = "SettingsSfx"
SettingsApply.MUSIC_GROUP = "SettingsMusic"
SettingsApply.UI_GROUP = "UiSfx"
SettingsApply.COMBAT_GROUP = "Combat"

-- PERFORMANCE ------------------------------------------------------------------
-- Optimized VFX: decorative particle counts (dust, chips, embers, smoke) are
-- multiplied by this and rounded down, so single puffs go and bursts thin out.
-- Flashes, tracers and hit markers (gameplay cues) are never scaled.
SettingsApply.VFX_EMIT_SCALE = 0.4
-- Automatic quality: `strikes` windows of `window` s in a row under `low` fps take one step; the first `grace` s after
-- a join, a zone change or a return to the window don't count.
-- `levels`: how many steps there are (2026-12-03: a third, live phones sat at a median 25-35 fps after the first two).
-- Each step reached logs one fixed warning ("[Perf] C auto quality N"), so the Error Report counts the devices.
SettingsApply.AUTO = { window = 3, low = 40, strikes = 2, grace = 6, levels = 3 }
-- The third step: OPTIMIZED TEXTURES (custom materials off) and no SurfaceGui in the world drawn past this many studs
-- (signs, screens, lockers: 178 of the lobby's 195 had no limit).
SettingsApply.LOW_GUI_DISTANCE = 80
-- Optimized lighting: post effects switched off on this client (Bloom and
-- ColorCorrection stay: they set the look and cost little).
SettingsApply.LOW_LIGHT_FX = {
	SunRaysEffect = true,
	DepthOfFieldEffect = true,
	BlurEffect = true,
}
SettingsApply.LIGHT_CLASSES = {
	PointLight = true,
	SpotLight = true,
	SurfaceLight = true,
}

-- INTERFACE --------------------------------------------------------------------
-- Hide HUD in a match: these match screens (PlayerScripts.UI.Match) are hidden.
-- The crosshair, scope, scoreboard, the draft, map vote and death / end screens stay.
SettingsApply.MATCH_HUD_GUIS = {
	"TopBar", -- round timer and score
	"BottomHud", -- health, ammo, Mods
	"KillFeed",
	"StatusTray",
}

-- Hide HUD in the lobby: the bottom bar (PLAY, menus) and its shades. The
-- player list and the top bar (Settings, the board) stay so the player can
-- turn it back on.
SettingsApply.LOBBY_HUD_GUIS = {
	"LobbyBar",
	"LobbyHudShade",
}
-- Hide Side Tasks (and Hide HUD): the side task list (the task Path panel,
-- LobbyClient Controllers/TaskPanel) and its match copy.
SettingsApply.SIDE_TASK_GUIS = {
	"LobbyTasks",
	"MatchTasks", -- the match's copy, before each round (Controllers/MatchTasksController)
}

-- COLOURBLIND ------------------------------------------------------------------
-- Palette swaps of the semantic colours (ColorCorrectionEffect has no colour
-- matrix, so a real filter isn't possible on Roblox). Measured with the
-- Machado 2009 simulation, Oklab distance (target 0.20): the default team pair
-- passes all three; the red hit highlight fails protan / deutan against grey
-- and green (0.03-0.14), so those modes swap it for amber (0.41). Unset fields
-- keep the default colour. `hitBase` only replaces the highlight while the
-- player's own BASE COLOR is still the default.
export type Palette = { ally: Color3?, enemy: Color3?, hitBase: Color3? }
SettingsApply.PALETTES = {
	Off = {} :: Palette,
	Protanopia = { hitBase = hex("FFC400") } :: Palette,
	Deuteranopia = { ally = hex("2F8CFF"), enemy = hex("FFB000"), hitBase = hex("FFC400") } :: Palette,
	Tritanopia = {} :: Palette, -- the defaults already pass (0.45 team, 0.26 hit vs grey)
}

return SettingsApply
