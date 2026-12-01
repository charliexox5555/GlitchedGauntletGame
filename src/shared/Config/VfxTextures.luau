--!strict
-- Image ids for the weapon VFX textures. These are the Image ids behind the
-- uploaded Decals (ParticleEmitter/Beam/ImageLabel need the Image, not the
-- Decal). `_2x2` sheets are flipbooks for FlipbookLayout.Grid2x2.
--
-- Realistic set (new direction): tools/vfx/make_real_vfx.py, sources in
-- art-source/vfx/real/. The flashes have their fire colours baked in; the
-- rest are grey and tinted in code.
-- Kept from the first set (tools/vfx/make_vfx_textures.py, art-source/vfx/):
-- the spark streak, the soft glow and the tracer gradient, all plain white.

return table.freeze({
	-- Feel pass 2 (2026-11-10): stylised, Valorant-like flashes with clean
	-- shapes (Codex image sheets, cut up by tools/vfx/make_shot_vfx.py). The
	-- procedural ones were 130264884057726 (front) and 123859178693153 (side).
	FLASH_FRONT_2x2 = "rbxassetid://91156038137129", -- star burst, seen down the barrel
	FLASH_SIDE_2x2 = "rbxassetid://124105892235080", -- side flame, base at the bottom
	IMPACT_2x2 = "rbxassetid://103365983879660", -- a bullet strike: hot core and spark spikes, colours baked
	SMOKE_2x2 = "rbxassetid://117925333534520",
	DUST_2x2 = "rbxassetid://109666546750603",
	CHIPS_2x2 = "rbxassetid://113906816207530", -- rock chips (tinted by surface colour)
	HOLE = "rbxassetid://128028546664274", -- bullet hole, neutral greys (tinted per material)
	SPARK = "rbxassetid://118834850594357", -- streak, head at the top
	GLOW = "rbxassetid://135016131754746",
	-- Feel pass 2 (2026-11-10, tools/vfx/make_shot_vfx.py → art-source/vfx/shot/).
	TRACER = "rbxassetid://75239334697161", -- u: tail -> head, tapering into a hot head (was 95042043941638, a plain gradient)
	TRACER_WAKE = "rbxassetid://120480355813374", -- the faint, broken vapour line a round leaves (u along it)

	-- Mod set (tools/vfx/make_mod_vfx.py → art-source/vfx/mods/): stylized,
	-- all white, tinted per viewer by Util/ModVfx.
	MOD_RING = "rbxassetid://75054036625076", -- crisp ring at r = 0.9 with an inner glow
	MOD_RING_DASHED = "rbxassetid://103210899817055", -- segmented rim with ticks
	MOD_SCAN = "rbxassetid://126323500739704", -- bright edge fading inward (Ping)
	MOD_HEX = "rbxassetid://88191641918196", -- tileable hex lines, 512 x 443 (V = 0.866 U)
	MOD_CHEVRON = "rbxassetid://129448031567779", -- three stacked chevrons pointing down (= a Top face's LookVector)
	MOD_GLOW = "rbxassetid://112631243473700", -- soft round glow
	MOD_SPARKLE = "rbxassetid://131441026395130", -- four-point star
	MOD_CROSS = "rbxassetid://107533110619347", -- plus (heal motes)

	-- Dash (tools/vfx/make_dash_vfx.py → art-source/vfx/abilities/dash/), all
	-- white, tinted per viewer (Util/WindFx, ModFeelController).
	DASH_WIND_TRAIL = "rbxassetid://93485856775142", -- wind wisps; u: head (left) -> tail
	DASH_AIR_BURST_2x2 = "rbxassetid://130185238645234", -- gust ring expanding over 4 frames
	DASH_PUFF_2x2 = "rbxassetid://86393263788167", -- soft dust puff dissipating over 4 frames
	DASH_SCREEN_STREAK = "rbxassetid://75317717584279", -- one soft wind streak, head on the left (now only WindFx's wisps)
	-- The wind stroke (2026-11-15 rework; tools/vfx/make_wind_stroke.py →
	-- art-source/abilities/Rework/v03/Textures/Wind_Stroke.png, decal
	-- 76106421221981): the one shape of the Dash and Updraft screen effects
	-- (Util/WindStrokes). Replaced the Updraft screen edge 123162845090695.
	WIND_STROKE = "rbxassetid://118728636893673", -- hard-edged wedge pointed at both ends, head on the left, tail 4x longer

	-- Molly (tools/vfx/make_molly_vfx.py → art-source/vfx/abilities/molly/).
	-- Fire keeps its own colours (Util/MollyFx).
	MOLLY_FLAME_4x4 = "rbxassetid://105580186626619", -- 16-frame looping flame cluster, base at the bottom
	MOLLY_SMOKE_2x2 = "rbxassetid://78112081932784", -- grey puff billowing and thinning (greyscale)
	MOLLY_EMBER = "rbxassetid://101128795307568", -- hot core + halo (greyscale)
	MOLLY_BURST_2x2 = "rbxassetid://132280358321008", -- the whoomp, side view, base at the bottom
	MOLLY_SCORCH = "rbxassetid://114053963453641", -- top-down burn mark; char in the middle 60%

	-- Frost (tools/vfx/make_frost_vfx.py → art-source/vfx/abilities/frost/),
	-- tinted cold blue in Util/FrostFx.
	FROST_MIST_2x2 = "rbxassetid://96058305432942", -- cold mist billowing and thinning
	FROST_BURST_2x2 = "rbxassetid://131740442911737", -- icy flash + shard front, shattering
	FROST_GROUND = "rbxassetid://79536369659364", -- top-down frost feathers (a floor decal)
	FROST_SHARD = "rbxassetid://110957978264323", -- a sharp ice glint
	FROST_CRYSTALS = "rbxassetid://71167177461946", -- a cluster of ice crystals (on bodies)
	FROST_VIGNETTE = "rbxassetid://127776803853487", -- frosted screen edges, clear centre
	FROST_VAPOR = "rbxassetid://112352390447122", -- a thin vapour wisp (u along it)

	-- Recon (tools/vfx/make_recon_vfx.py → art-source/vfx/abilities/recon/).
	RECON_SCAN_RING = "rbxassetid://71532207555430", -- crisp scan edge, glow trailing inward
	RECON_SCAN_SPHERE_2x2 = "rbxassetid://80233919811742", -- an expanding scan shell (flipbook)
	RECON_GLOW = "rbxassetid://112986690063111", -- soft glow, hot core (the dart's light)
	RECON_TRAIL = "rbxassetid://102081301769659", -- a thin light streak, head on the left
	RECON_SPARK = "rbxassetid://100198570257307", -- a spark streak (the dart destroyed)

	-- Heal Orb (tools/vfx/make_healorb_vfx.py → art-source/vfx/abilities/healorb/),
	-- tinted soft green-teal in Util/HealFx.
	HEALORB_SWIRL = "rbxassetid://125851907441357", -- swirling light, seamless (the orb's ForceField shell)
	HEALORB_MOTE = "rbxassetid://139817771058197", -- a soft glowing mote
	HEALORB_WISP_2x2 = "rbxassetid://88575531654697", -- a curling light wisp (flipbook)
	HEALORB_RIBBON = "rbxassetid://115665578237713", -- braided light, u along the beam (seamless in u)
	HEALORB_BURST_2x2 = "rbxassetid://100726640186038", -- a soft light burst (flipbook)
	HEALORB_RING = "rbxassetid://126560015232294", -- top-view soft halo ring
	HEALORB_EDGE = "rbxassetid://110803234844699", -- full-screen edge glow (centre clear)

	-- Stim (tools/vfx/make_stim_vfx.py → art-source/vfx/abilities/stim/), tinted
	-- electric yellow in Util/StimFx.
	STIM_ARC_2x2 = "rbxassetid://114482185748553", -- four crackle frames (flipbook, random frame)
	STIM_BOLT = "rbxassetid://113538195562079", -- a lightning bolt, u along it (Beam)
	STIM_RING = "rbxassetid://89495836564073", -- top-view zone edge with arcs, centre clear
	STIM_SPARK = "rbxassetid://93602845421112", -- a spark streak (VelocityParallel)
	STIM_EDGE = "rbxassetid://105967176478968", -- full-screen electric edge glow (centre clear)

	-- Recall (tools/vfx/make_recall_vfx.py → art-source/vfx/abilities/recall/),
	-- tinted violet in Util/RecallFx.
	RECALL_SHIMMER_2x2 = "rbxassetid://112883056580484", -- glints and fragments (flipbook, random frame)
	RECALL_FLASH = "rbxassetid://85958731477951", -- a soft flash with streaks (arrival / departure)
	RECALL_RING = "rbxassetid://90555324299037", -- top-view ring, centre clear (anchor halo, arrival)
	RECALL_MOTE = "rbxassetid://92235284417353", -- a soft glowing mote
	RECALL_WARP = "rbxassetid://96699089140331", -- full-screen streaks pulling inward (centre clear)

	-- The rework texture set (vault/02 Art/Ability VFX Direction.md → Texture
	-- set), all greyscale, tinted in code by Util/FireFx and the other element
	-- modules. Sources in art-source/abilities/Rework/v03/Textures/. STAND-IN:
	-- plain Pillow shapes (tools/vfx/make_rework_standins.py) until the owner's
	-- ChatGPT picks replace them (same file name, re-upload, swap the id here).
	FLAME_SHEET_4x4 = "rbxassetid://78155163253287", -- T_FlameSheet (Blender render, final): tongues curl and break off, frame 1 top left (decal 114907753756805)
	FLASH_BEAMS = "rbxassetid://111031757451667", -- Flash v4: wide soft beams (tools/vfx/make_flash_layers.py)
	FLASH_STREAKS = "rbxassetid://83885430715928", -- ... fine crisp streaks
	FLASH_HALO = "rbxassetid://118589583488997", -- ... a soft halo round the core
	FLASH_RAYS = "rbxassetid://131808559990708", -- light rays fanning from a hot core (tools/vfx/make_flash_starburst.py)
	T_CHIP = "rbxassetid://110341416119736", -- STAND-IN: faceted diamond chip (decal 123534502111001)
	T_STREAK = "rbxassetid://104254723912529", -- STAND-IN: long stroke pointed at both ends, vertical (decal 106614138743455)
	T_PUFF = "rbxassetid://92072734048844", -- STAND-IN: faceted puff, three greys (decal 76370743815827)
	T_RING = "rbxassetid://97644638931490", -- STAND-IN: 16-segment ring, four cut gaps (decal 75563038611258)
	T_FLASH = "rbxassetid://124638098094424", -- STAND-IN: four-point flash, octagon core (decal 133579224655627)
	T_FROST_CORNER = "rbxassetid://97490918317013", -- STAND-IN: ice from the top-left corner (decal 80039929191116)

	-- Sudden-death zone (tools/vfx/make_zone_vfx.py → art-source/vfx/zone/): white, tiles left-right.
	ZONE_WALL = "rbxassetid://108018292345432", -- glitch-storm curtain, top fades out (decal 116087755457548)
	ZONE_GLITCH = "rbxassetid://128662496057045", -- sparse pixel blocks and streaks (decal 110875138601582)

	-- Tempest-Strike skin (2026-11-21, ChatGPT app → art-source/vfx/tempest/raw/, decals in
	-- art-source/uploads.json), all white/grey, tinted cyan in code (Util/TempestFx, TempestIdle).
	TEMPEST_FLASH_FRONT_2x2 = "rbxassetid://97807594653337", -- four-point shuriken star, head-on
	TEMPEST_FLASH_SIDE_2x2 = "rbxassetid://120162413218716", -- spear of light pointing right, star at the left base
	TEMPEST_DROPLETS_2x2 = "rbxassetid://107132207407221", -- faceted droplets bursting outward over 4 frames
	TEMPEST_SPLASH_2x2 = "rbxassetid://128397554140678", -- water crown + ring expanding over 4 frames
	TEMPEST_ARC_2x2 = "rbxassetid://117194314082417", -- thin branching arcs, left to right, 4 shapes
	TEMPEST_STATIC_MARK = "rbxassetid://99394363421524", -- crackle scorch decal
	TEMPEST_WATER_RIBBON = "rbxassetid://107153772972177", -- laminar ribbon, tiles left to right
	TEMPEST_GLOW_BAND = "rbxassetid://97366507211773", -- soft white band, hot core line, even along U (tools/vfx/make_katana_vfx.py; decal 83697426300765)
	TEMPEST_WATER_TRACER = "rbxassetid://113759566097094", -- razor streak, head on the right, droplets trailing

	-- The arena portal (tools/vfx/make_portal_vfx.py → art-source/vfx/portal/): white, tinted gold in code;
	-- the pictures are our map-vote pictures cut to the card's slanted outline.
	PORTAL_FRAME = "rbxassetid://106730229186325", -- one card frame, 820 x 1024 (decal 81584154716818)
	PORTAL_CARD = "rbxassetid://82179267588135", -- the whole card, filled (decal 109388425936165)
	PORTAL_MINI = "rbxassetid://130747401601290", -- a small card (particle; decal 106370767042186)
	PORTAL_FLOW = "rbxassetid://83661732626758", -- thin strokes running up, seamless in V (decal 128751600690941)
	PORTAL_DEAL = "rbxassetid://105166439140433", -- card outlines adrift, seamless (decal 123349227261107)
	PORTAL_PIC_BIG_ARENA = "rbxassetid://137381377198297", -- decal 104705536615091
	PORTAL_PIC_DOCKYARD = "rbxassetid://120912907648326", -- decal 81394116360909
	PORTAL_PIC_CANYON = "rbxassetid://138203003995593", -- decal 90212873910126
	PORTAL_PIC_FOUNDRY = "rbxassetid://134315793740342", -- decal 134906320093269
})
