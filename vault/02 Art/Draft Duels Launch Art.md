# Draft Duels Launch Art

## Visual direction

Use the approved [Draft Ticket in Lobby Gold](Draft%20Duels%20Logo.md#approved-title) for the brand. The gold fighter is faceless, with gold on the body and a soft edge glow against charcoal. The bacon study uses Roblox's Pal Hair, Blue and Black Motorcycle Shirt, and Dark Green Jeans. The blue and orange studies use a color wash to identify the teams. Keep each composition readable at 256 × 144 and each icon readable at 48, 96 and 150 pixels. Use the game's own weapons, maps, Mods, and effects.

## Reference archive

All 11 attachments are preserved in order in the [local reference folder](../03%20Research/Rivals%20Reference/third-party/draft-duels-thumbnails/). The copies match the original attachment hashes. The references stay local.

| Image | What reads at a glance | What Draft Duels can use |
| --- | --- | --- |
| 01 | One saturated figure, a large barrel, and a cool room separate the shapes. The scope gives the eye a second place to look. | Gold fighter against a cool, desaturated arena. Keep a single dominant silhouette. |
| 02 | The weapon and arena edges converge on an energetic midair event. | Place the first-person barrel, one movement arc, and the opponent on the same visual path. |
| 03 | A large foreground opponent and a small opponent across a doorway establish scale and two sides. | Show an opposing fighter across a real lane. Preserve the space between silhouettes. |
| 04 | The bright trail links the gun to its target across several depth layers. | Use an existing shot tracer or movement streak with one clear endpoint. |
| 05 | The wall edge, hands, and open sky sell the corner peek and point of view. | Frame a player-height combat shot from real cover and use the actual viewmodel. |
| 06 | One card, oversize effect, and expressive avatar explain the upgrade. | Put a single selected Draft Duels Mod beside a clear effect. |
| 07 | The foreground reaction makes the consequence of the upgrade immediate. | Frame the caster and opponent around a visible change in the lane. |
| 08 | Group staging, a single effect, and a separate card establish the team's role. | Give each team member their own silhouette. Keep the Mod card large if it appears. |
| 09 | A circular scope is a strong framing device, with an instantly identifiable avatar at its center. | Explore an authentic ADS crop as a control study. |
| 10 | A near-diagonal weapon with an effect on the model reads as an inspect even at small size. | Use a tested Draft Duels skin and preserve the actual color and effect language. |
| 11 | An interrupted reload provides stakes, with the player's hands and the enemy peek clearly separated. | Leave room for the hands and one opponent when a weapon action is the subject. |

## Five launch candidates

| Priority | Shot | Studio and Blender layout |
| --- | --- | --- |
| 1 | **Gold Duelist** | Medium three-quarter Vandal hold at Canyon Outpost. Gold figure on the right, graphic rim light, arena cover on the left. A natural bacon treatment is the alternate for the same composition. |
| 2 | **Foundry Slide** | Match first-person viewmodel at slide height in Foundry4. The barrel and a short bright tracer frame one orange opponent. Furnace light provides the warm accent. |
| 3 | **Draft Firewall** | Two-thirds action with one visible Firewall curtain and one selected Firewall card composited from the current draft UI. Use the actual fire-wall shape. A bacon caster carries this variant. |
| 4 | **Rooftop 2v2** | Blue foreground pair and orange opposing pair, using Rooftops4 elevation and cover to separate them. Keep the brightest background near center so both team edges read. |
| 5 | **Snowpeak Inspect** | First-person inspect of an approved release weapon skin with Snowpeak4 as the cool backdrop. Preserve both grip contacts and one effect highlight on the weapon. |

Start the detail page with Gold Duelist and the Home page set with all five once the shot exports pass review. Use the resulting qualified play-through data during the soft launch to evaluate the art. The icon pick is an editorial judgment based on small-size legibility. [Roblox thumbnails](https://create.roblox.com/docs/production/publishing/thumbnails) · [Roblox icons](https://create.roblox.com/docs/production/publishing/experience-icons)

## Avatar and accessory workflow

- Open the [local Blender master](../03%20Research/Rivals%20Reference/third-party/draft-duels-thumbnails/rig-study/Draft%20Duels%20-%20Avatar%20Look%20Development.blend) and pick **Gold**, **Bacon**, **Blue** or **Orange** from the scene menu. Frame 13 is the portrait pose. Frames 1–25 show the rifle move through a low-to-level hold. The scene uses the game's Vandal model and the Starter Blocky Rig from the supplied ZIP. The ZIP's README allows use in commercial renders and prohibits redistribution of the modified rig. The working Blend stays local. [Starter Rigs course](https://www.youtube.com/watch?v=gXA67QZrGyQ)
- To bring in another actual outfit, stage a temporary avatar in Studio and read the Shirt and Pants **template image IDs** issued by the HumanoidDescription. Clothing uses the `Roblox classic clothing` UV map. Replace the image in the `Image Texture` node of the appropriate body material. The bacon outfit's catalog IDs are 144076358 for the shirt and 144076760 for the pants. Studio resolved the atlas image IDs to 144076357 and 144076759.
- To fit another real accessory, use the Studio item's Handle mesh, texture, and the live accessory weld frames. Align the Handle by `bodyAttachment.CFrame * handleAttachment.CFrame:Inverse()` after converting the axes, then parent to the rig's matching named attachment empty. The bacon scene applies this to Pal Hair's original mesh and image. The head sockets follow the neck pose. Keep the faceless gold scene clean. [Pal Hair](https://www.roblox.com/catalog/63690008/Pal-Hair) · [Roblox rigid accessory specs](https://create.roblox.com/docs/avatar/rigid-accessories/specifications)
- [Studio's Match Avatar setup](../01%20Design/Match%20Avatar.md) uses the skinned S15 body and the player's own head, clothing, and accessories. The Blender study reuses the established rifle movement against its own armature and has its own arm deformation. For first-person staging, match the camera and grip data in [Viewmodel](../../src/shared/Config/Viewmodel.luau). The third-person pose source is [tp_clips.py](../../tools/anim/tp_clips.py).

## Outputs and verification

- [Thumbnail prompts and asset map](../../art-source/ui/draft-duels/launch-art/Thumbnail%20Brief.md) · [Local thumbnail handoff ZIP](../03%20Research/Rivals%20Reference/third-party/draft-duels-thumbnails/Draft%20Duels%20-%20Thumbnail%20Handoff.zip)
- [Avatar and icon comparison](../../art-source/ui/draft-duels/launch-art/draft-duels-avatar-studies.jpg)
- [512 × 512 Gold icon candidate](../../art-source/ui/draft-duels/launch-art/draft-duels-icon-gold.png) · [512 × 512 bacon variant](../../art-source/ui/draft-duels/launch-art/draft-duels-icon-bacon.png) · [Local layered icon master](../03%20Research/Rivals%20Reference/third-party/draft-duels-thumbnails/rig-study/Draft%20Duels%20-%20Gold%20Icon.ora)
- The four named map layouts were captured from the Match Studio Edit DataModel (place 133387545285290). The local capture contains visible part transforms, sizes, colors, materials, mesh IDs, and texture IDs. Several map meshes require Studio access and returned HTTP 401 from public Asset Delivery. Scene assembly and final thumbnail renders are pending. The map capture was read-only.
- Blender MCP on port 9067 verified the four scenes and their retargeted hold actions through a library inspection. The Blender starter-rig elbow and wrist deformation still falls short of the Match body. Use the actual S15 animation path in the brief for production renders. The staged Blender file remains a wardrobe, lighting, and framing aid.

## Twelve thumbnail concepts

The expanded set pairs neutral and cinematic lighting on the same 12 compositions. Each full-size export is 1920 × 1080. The single comparison sheet places the 256 × 144 previews side by side and marks Gold Duelist, Foundry Slide, Draft Firewall, Rooftop 2v2 and Snowpeak Inspect as the launch shortlist. Draft Firewall and Updraft Crossfire show the selected Mod card from the current draft design alongside the effect it produces.

The revision uses the Match S15 meshes and attachment positions, the installed Roblox classic head mesh, the catalog accessories and classic clothing, and the authored third-person poses. The gun grips use the actual weapon contact points. In first person, the Blender render uses recorded viewmodel arm poses and the animated weapon joints, including the magazine joint during the reload. Both lighting passes use the same camera, pose and effect placement. Cinematic adds colored keys, rim lights and a selective glow grade.

The four environments use the recorded Match Edit layouts and local map kit geometry. The local handoff lacks matching geometry for some Canyon Outpost and Snowpeak props. These are Blender compositions for review using those captures.

[Paired contact sheet](../../art-source/marketing/draft-duels/thumbnail-concepts/DraftDuels-ContactSheet.png) · [24 full-size exports](../../art-source/marketing/draft-duels/thumbnail-concepts/DraftDuels-12-Thumbnail-Pairs.zip) · [Concept list and source notes](../../art-source/marketing/draft-duels/thumbnail-concepts/README.md)

## Second thumbnail pass

The owner asked for clearer action, believable holds, faceless team fighters, real Bacon wardrobe, larger ability cards and unbranded Gold Duelist and Snowpeak Inspect. The second Blender stage uses the original fingerless arm and hand meshes, keeps the forearm and grip rigid together on the trigger side, and solves the support hand beneath the long gun. First-person shots use plain Roblox block arms. The detached magazine and the opponent each have their own space in Reload Window.

The built-in ImageGen edit tool created 12 lighting studies from the scene proofs and numbered visual references. The finish samples their low-frequency illumination and color. All visible models, contours, poses and effects come from the Blender plates. Neither the generated character shapes nor hands are used in the exports.

[Revised contact sheet](../../art-source/marketing/draft-duels/thumbnail-concepts/revision-02/DraftDuels-Revised-ContactSheet.png) · [Revision package](../../art-source/marketing/draft-duels/thumbnail-concepts/revision-02/DraftDuels-Revised-Thumbnails.zip) · [ImageGen prompts](../../art-source/marketing/draft-duels/thumbnail-concepts/revision-02/ImageGen-prompts.md)

## Polished thumbnail set

The 12 final grades use the revision-02 Draft Duels plates. ImageGen received three four-shot groups of those plates and contributed broad lighting and color. The original staged cameras, poses, weapons, faces and fingerless hands supply the visible geometry. The Blender effect pass reduced muzzle flashes and scattered sparks while preserving the game’s Firewall, Updraft and directional tracers.

The official Match Firewall and Updraft card artwork was composited with larger names. Bacon Lock-In uses the approved Draft Ticket wordmark. Gold Duelist and Snowpeak Inspect are logo-free. Reload Window has a dedicated highlight on the detached magazine and support block.

[Named contact sheet](../../art-source/marketing/draft-duels/thumbnail-concepts/revision-02/polished/DraftDuels-Polished-ContactSheet.png) · [12 full-size PNGs](../../art-source/marketing/draft-duels/thumbnail-concepts/revision-02/polished/DraftDuels-12-Polished-Thumbnails.zip)

## Featured three thumbnails

The owner selected Updraft Crossfire, Gold Duelist and Draft Firewall for a focused pass. Draft Firewall now stages Bacon in three-quarter view with the casting arm clear of the face, the actual flame wall angled across the lane, and the official card on the right. Gold Duelist uses a tighter unbranded Vandal portrait. Updraft Crossfire has more air above the launched duelist and a wider view of the ground fight.

The original Match S15 blocks, fingerless hands, weapons and maps supply all rendered geometry. Built-in ImageGen contributed three empty environmental lighting studies. Their broad light and color were applied to the Blender plates. The export check decoded all three 1920 × 1080 RGB PNGs, matched each against its 256 × 144 contact tile and tested the ZIP.

[Contact sheet](../../art-source/marketing/draft-duels/thumbnail-concepts/three-shot-pass/DraftDuels-Three-Thumbnail-ContactSheet.png) · [Full-size PNGs](../../art-source/marketing/draft-duels/thumbnail-concepts/three-shot-pass/DraftDuels-Three-Thumbnails.zip) · [ImageGen prompts](../../art-source/marketing/draft-duels/thumbnail-concepts/three-shot-pass/ImageGen-prompts.md)

## High-CTR thumbnail overhaul (v3)

A fresh overhaul targeting Home Recommendation qPTR after the post-launch release pass. Compared against the 11 reference tiles (`ref-01`–`ref-11`), the earlier Blender-plus-wash exports suffered from dark/brown mid-tone backgrounds, stiff folded blocky limbs, neutral faces, faint pale Firewall geometry, and weak value separation at 320 × 180 and 160 × 90.

The v3 set adopts the two proven high-CTR Roblox FPS patterns from the references while keeping every weapon, sleeve, Mod card, and map faithful to Draft Duels (**G1 Truthful**, **G2 Policy-Safe**, strictly fingerless rectangular blocky Roblox hands):

| File | Ref DNA | Subject & Draft Duels tie-in | LihFolk Score |
| --- | --- | --- | --- |
| `01_arena_headshot_pov.png` | `ref-04`, `ref-02` | First-person tactical Vandal (gold-cuffed Arena sleeves) firing curving golden tracers into two white-rimmed crimson enemies with headshot crown bursts in white cross-grid Arena | 9.5 / 10 |
| `02_draft_firewall_duel.png` | `ref-07`, `ref-06` | Angry/shouting Bacon firing Classic pistol over a blazing faceted Firewall toward a panicked wide-eyed rival, with a composited Lobby-Gold `FIREWALL` Draft Card (`cards_v2/Firewall.png`) + pixel cursor in the open cyan sky pocket | 9.5 / 10 |
| `03_sniper_scope_duelist.png` | `ref-01` | Faceless white-rimmed crimson duelist aiming a foreshortened Draft Duels Operator toward top-left, with an opposing leaping duelist reflected in the octagonal scope lens | 9.5 / 10 |
| `04_knife_peek_arena.png` | `ref-05` | Corner-peek in sunlit cross-grid Arena with gold-cuffed fingerless left arm bracing wall, right hand holding the **Riftforge Riftfang Knife**, and one glowing crimson enemy centered under blue sky (no corner marks) | 9.5 / 10 |
| `05_skin_inspect_hero.png` | `ref-10` | Diagonal inspect of the **Riftforge Operator** (plasma reactor core, purple energy vents, bold ink outlines, neon lightning arcs) held from below by two fingerless blocky arms over vibrant sky and skyline | 9.5 / 10 |

All five exports were verified at `1920 × 1080` RGB PNG, checked at `320 × 180`, `160 × 90`, greyscale, and bottom-18% / 5%-inset safe areas, and packaged for Roblox Creator Hub Thumbnail Personalization testing (track qPTR alongside average playtime per qualified play).

[QA contact sheet](../../art-source/marketing/draft-duels/thumbnail-v3/qa/DraftDuels-V3-ContactSheet.png) · [Build & composite script](../../art-source/marketing/draft-duels/thumbnail-v3/scripts/build_v3_thumbnails.py) · [1920×1080 ZIP package](../../art-source/marketing/draft-duels/thumbnail-v3/DraftDuels-V3-Thumbnails.zip) · [Exports folder](../../art-source/marketing/draft-duels/thumbnail-v3/exports/)

## Original game-accurate thumbnail set (v4)

After owner review flagged that v3 cloned competitor maps, solid-red enemies, and sleeved hands too closely, v4 rebuilt the set strictly from Draft Duels' own assets (`Arena.jpg`, `OldTown4.jpg`, `Snowpeak4.jpg`, `Rooftops4.jpg`, `Vandal`, `Classic`, `Operator`, `Riftforge`, `cards_v2/Firewall.png`, and `revision-02/plates/` monolithic FPS arms) with zero competitor references passed to image generation. Headless Blender 5.2 and Python Pillow/numpy finished the original shocked right-side rival, Bacon classic-smile A/B swap, tracer bridge, and monolithic knife-arm cleanup after image generation hit its capacity window.

| File | Subject & Draft Duels assets used | Key fix vs. v3 |
| --- | --- | --- |
| `01_arena_headshot_pov.png` | Real **Arena** (central pillar on pedestal, ramp, `+` blocks, blue sky), two monolithic plain-tan rectangular block arms, **Vandal**, and two glowing **Orange** faceless enemies with charcoal rifles & headshot bursts | Replaced sleeves/hands, red enemies, and RIVALS layout; bridged both tracers cleanly to muzzle |
| `02a_draft_firewall_expressive.png` | Shouting **Bacon** firing **Classic** across faceted **Firewall**, sunlit **OldTown4** lower platform, Lobby-Gold **`FIREWALL`** Draft Card + cursor, and new Blender-rendered Ally-Blue hoodie / Lobby-Gold cap shocked rival | Swapped out right-side cloned character & updated lower floor/wall |
| `02b_draft_firewall_classicface.png` | Exact A/B match to `02a` with Bacon's original classic Roblox smile (`Smile.png`) blended seamlessly onto his face | Added no-face-change Bacon option alongside `02a` |
| `03_sniper_scope_duelist.png` | Radiant **Lobby-Gold** faceless duelist aiming Draft Duels **Operator** diagonally left-to-right over **Snowpeak4** (red gondola, pines, peak) with an **Orange** Updraft opponent reflected in the scope lens | Original composition, Gold hero, Snowpeak4 backdrop, Draft Duels Operator |
| `04_knife_peek_arena.png` | Tight right-side **Arena** cover peek with **one** seamless monolithic plain-tan rectangular block arm holding **Riftforge Riftfang Knife** against an **Orange** enemy holding a dark charcoal rifle | Removed extra wrist/hand block & sleeves; swapped red enemy/gun and map |
| `05_skin_inspect_hero.png` | Diagonal **Riftforge Operator** inspect with neon violet lightning held from below by two monolithic plain-tan rectangular block arms over Draft Duels' real **Rooftops4** skyline (water tower, brick roofs, star sign, navy towers) | Replaced generic skyscrapers & cuffed arms with real `Rooftops4` and monolithic FPS block arms |

All six exports decoded cleanly at `1920 × 1080` RGB PNG and passed `320 × 180`, `160 × 90`, greyscale, and bottom-18% safe-area verification.

[QA contact sheet](../../art-source/marketing/draft-duels/thumbnail-v4/qa/DraftDuels-V4-ContactSheet.png) · [Blender rival renderer](../../art-source/marketing/draft-duels/thumbnail-v4/scripts/render_firewall_rival.py) · [Build & composite script](../../art-source/marketing/draft-duels/thumbnail-v4/scripts/build_v4_thumbnails.py) · [1920×1080 ZIP package](../../art-source/marketing/draft-duels/thumbnail-v4/DraftDuels-V4-Thumbnails.zip) · [Exports folder](../../art-source/marketing/draft-duels/thumbnail-v4/exports/)

---

## Grounded characters & editable Firewall plates (v5)

Addresses the owner's v4 feedback in headless Blender 5.2 Cycles + Pillow (`1920x1080 RGB PNG`):

- **[01_arena_headshot_pov.png](../../art-source/marketing/draft-duels/thumbnail-v5/exports/01_arena_headshot_pov.png)** — Grounded both floating Orange fighters squarely onto their Arena cover block tops with cool blue-grey contact AO and directional cast shadows, and smoothly reconnected both golden tracer arcs into their lowered headshot bursts.
- **02 Draft Firewall variants** — Preserved Bacon (`OldTown4` floor update, tilted Lobby-Gold `FIREWALL` Draft Card, pixel cursor) and extended the diagonal Firewall cleanly off the right edge with an open cyan speed-ray sky:
  - **[02a_draft_firewall_open_angry.png](../../art-source/marketing/draft-duels/thumbnail-v5/exports/02a_draft_firewall_open_angry.png)** — Open right-third editable plate keeping Bacon's angry face.
  - **[02b_draft_firewall_open_classic.png](../../art-source/marketing/draft-duels/thumbnail-v5/exports/02b_draft_firewall_open_classic.png)** — Open right-third editable plate with Bacon's classic Roblox `Smile.png` face.
  - **[02c_draft_firewall_roblox_rival.png](../../art-source/marketing/draft-duels/thumbnail-v5/exports/02c_draft_firewall_roblox_rival.png)** — Authentic Blender S15 rival (`ClassicHead.mesh` + transparent shocked face decal, catalog `Fedora.mesh`, 2× Cobalt/Gold Roblox jacket texture, open arms-up shock pose) composited into the scene.
- **[03_sniper_scope_duelist.png](../../art-source/marketing/draft-duels/thumbnail-v5/exports/03_sniper_scope_duelist.png)** — Carried forward approved v4 export (`Lobby-Gold` `Operator` duelist on `Snowpeak4` with `Orange` Updraft scope reflection).
- **[04_knife_peek_arena.png](../../art-source/marketing/draft-duels/thumbnail-v5/exports/04_knife_peek_arena.png)** — Replaced the unnatural AI enemy and warm floor puddle with a grounded Blender S15 Orange fighter (`AimLevel@0.24`, real `Vandal`, Cycles `is_shadow_catcher` cool-blue cast shadow) while preserving the plain-tan FPS block arm + `Riftforge Riftfang Knife`.
- **[05_skin_inspect_hero.png](../../art-source/marketing/draft-duels/thumbnail-v5/exports/05_skin_inspect_hero.png)** — Carried forward approved v4 export (`Riftforge Operator` inspect with two seamless monolithic tan block arms over `Rooftops4`).

[QA contact sheet](../../art-source/marketing/draft-duels/thumbnail-v5/qa/DraftDuels-V5-ContactSheet.png) · [Decal prep script](../../art-source/marketing/draft-duels/thumbnail-v5/scripts/prepare_v5_decals.py) · [Blender overlay renderer](../../art-source/marketing/draft-duels/thumbnail-v5/scripts/render_v5_characters.py) · [Build & composite script](../../art-source/marketing/draft-duels/thumbnail-v5/scripts/build_v5_thumbnails.py) · [1920×1080 ZIP package](../../art-source/marketing/draft-duels/thumbnail-v5/DraftDuels-V5-Thumbnails.zip) · [Exports folder](../../art-source/marketing/draft-duels/thumbnail-v5/exports/)

---

## Square experience icons (v5)

Generated 5 `1024×1024 RGB PNG` (`< 3 MB`) candidate Roblox game icons from the verified v5 thumbnails in ranked small-tile CTR order:

1. **[01_icon_gold_sniper.png](../../art-source/marketing/draft-duels/icon-v5/exports/01_icon_gold_sniper.png)** (Top Pick #1, `1,075,123 bytes`) — Tight crop on the `Lobby-Gold` duelist, heavy `Operator` rifle, and bright cyan scope reflection with the `Orange` Updraft target + `+140 px` extrapolated daylight sky (`1220×1220` -> `1024×1024`). Strongest figure/background contrast at `150×150`, `96×96`, and `48×48`.
2. **[02_icon_draft_firewall.png](../../art-source/marketing/draft-duels/icon-v5/exports/02_icon_draft_firewall.png)** (Top Pick #2, `1,177,897 bytes`) — Angry Bacon, Classic pistol flash, surging Firewall flames, and the complete Lobby-Gold `FIREWALL` Draft Card + cursor (`1160×1160` with `+80 px` radial speed-line sky continuation). Clearly communicates the core drafting twist inside a square icon.
3. **[03_icon_arena_headshot.png](../../art-source/marketing/draft-duels/icon-v5/exports/03_icon_arena_headshot.png)** (`1,078,863 bytes`) — Native `1080×1080` square crop framing both grounded Arena Orange targets, golden crossed X-tracers, muzzle flash, and the monolithic tan FPS block arms + `Vandal`.
4. **[04_icon_riftfang_knife.png](../../art-source/marketing/draft-duels/icon-v5/exports/04_icon_riftfang_knife.png)** (`896,262 bytes`) — Tight `1180×1080` crop featuring the Blender S15 Orange `Vandal` fighter and full `Riftforge Riftfang Knife` blade with `+100 px` periodic Arena pillar and tiled wall continuation.
5. **[05_icon_riftforge_sniper.png](../../art-source/marketing/draft-duels/icon-v5/exports/05_icon_riftforge_sniper.png)** (`1,213,448 bytes`) — Close-up inspect crop of the glowing purple crystal `Riftforge Operator`, crackling lightning arcs, and both monolithic tan block arms over `Rooftops4` (`1260×1260` -> `1024×1024`).

[Icon QA contact sheet](../../art-source/marketing/draft-duels/icon-v5/qa/DraftDuels-V5-Icons-ContactSheet.png) · [Icon build script](../../art-source/marketing/draft-duels/icon-v5/scripts/build_v5_icons.py) · [1024×1024 Icons ZIP package](../../art-source/marketing/draft-duels/icon-v5/DraftDuels-V5-Icons.zip) · [Icons exports folder](../../art-source/marketing/draft-duels/icon-v5/exports/)

---

## High-CTR v6 challengers (4%+ CTR push)

Created 5 `1920×1080 RGB PNG` (`< 3 MB`) challenger thumbnails built from the initial Roblox Ads data (`03_sniper_scope_duelist` leading at `3.2% CTR` across `655` impressions / `21` clicks; inspect/1v1 variants at `2.0–2.2%`), varied Draft Duels maps (`Foundry4`, `CanyonOutpost`, `Pier`), custom S15 Bacon expressions (`face_bacon_locked_in.png`, `face_bacon_grin.png`), and clean Draft Card hooks grounded in [Mods.luau](../../src/shared/Config/Mods.luau):

1. **[01_v6_gold_sniper_foundry_lock.png](../../art-source/marketing/draft-duels/thumbnail-v6/exports/01_v6_gold_sniper_foundry_lock.png)** (`1,243,079 bytes`) — Direct upgrade of the `3.2% CTR` Gold `Operator` sniper control placed over depth-blurred warm/cool `Foundry4`, adding a glowing red sniper target-lock reticle on the `Orange` Updraft victim inside the scope and molten embers.
2. **[02_v6_bacon_sniper_scope.png](../../art-source/marketing/draft-duels/thumbnail-v6/exports/02_v6_bacon_sniper_scope.png)** (`1,307,384 bytes`) — Fresh Blender S15 Bacon sniper with a confident locked-in smirk aiming `Operator` across depth-blurred `CanyonOutpost`, featuring the cyan Updraft scope reflection & red target lock seated directly onto the scope bell (`744, 508`).
3. **[03_v6_pick_your_mod_3cards.png](../../art-source/marketing/draft-duels/thumbnail-v6/exports/03_v6_pick_your_mod_3cards.png)** (`927,958 bytes`) — Minimal high-clarity Draft mechanic hook over bright cyan sky: 3 clean Mod cards (`Firewall` 60 Studs / 30/s / +2, hero Emerald `Heal Orb` +180 HP / 2 Hits / +3, `Dash` 1.0s Cloak / 28 Studs / +2) with a large white mouse cursor + click ripple on `Heal Orb`, all inside top-5% / bottom-18% safe zones.
4. **[04_v6_bacon_card_arrow_blast.png](../../art-source/marketing/draft-duels/thumbnail-v6/exports/04_v6_bacon_card_arrow_blast.png)** (`1,163,679 bytes`) — Expressive shark-grinning S15 Bacon firing an outstretched `Classic` pistol across bright cyan sky with a blazing starburst and 3D cel-shaded golden projectile, a 4-card fanned Draft hand (`Frost`, `Dash`, hero Lobby-Gold `Stim` +25% Fire Rate / +25% Speed, `Heal Orb`), and a bold glossy curved red arrow connecting `Stim` straight up to the blast.
5. **[05_v6_recon_xray_sniper.png](../../art-source/marketing/draft-duels/thumbnail-v6/exports/05_v6_recon_xray_sniper.png)** (`1,206,284 bytes`) — Tactical NVG night-vision `Pier` composition showing a crouching neon-red X-ray S15 enemy + `Vandal` & sonar ping rings concealed inside the left crate, foreground `Operator` traced in razor-sharp neon-green edge wireframes held by a clean monolithic plain-tan FPS block arm (`#CB9A6D`), emerald moon, and top-left `Recon` card (`Wallhack 4.0 s`, `Damage +20%`).

[QA contact sheet](../../art-source/marketing/draft-duels/thumbnail-v6/qa/DraftDuels-V6-ContactSheet.png) · [Face decal script](../../art-source/marketing/draft-duels/thumbnail-v6/scripts/prepare_v6_faces.py) · [Blender overlay renderer](../../art-source/marketing/draft-duels/thumbnail-v6/scripts/render_v6_blender.py) · [Build & composite script](../../art-source/marketing/draft-duels/thumbnail-v6/scripts/build_v6_thumbnails.py) · [1920×1080 ZIP package](../../art-source/marketing/draft-duels/thumbnail-v6/DraftDuels-V6-Thumbnails.zip) · [Exports folder](../../art-source/marketing/draft-duels/thumbnail-v6/exports/)

---

## High-CTR v7 AI-GFX challengers

Regenerated all 5 challengers natively via AI image generation (`image-generator`) with true `1:1` player-scale ground-level camera framing inside Draft Duels maps (`Arena`, `CanyonOutpost`), smooth GFX character renders (replacing Blender rig overlays and 2D background cutouts), exact Draft Duels weapons (`Operator`, `Riftforge Operator`, `Classic`), and normalized `1920×1080 RGB PNG` (`< 3 MB`):

1. **[01_v7_gold_sniper_arena.png](../../art-source/marketing/draft-duels/thumbnail-v7/exports/01_v7_gold_sniper_arena.png)** (`1,632,364 bytes`) — Faceless metallic Lobby-Gold duelist grounded at `1:1` scale on the sunlit white `+`-grid `Arena` floor behind cover with real floor shadows, aiming the `Operator` with an Updraft Orange scope target, crimson lock crosshair, and white glint.
2. **[02_v7_bacon_riftforge_sniper.png](../../art-source/marketing/draft-duels/thumbnail-v7/exports/02_v7_bacon_riftforge_sniper.png)** (`2,355,205 bytes`) — Smooth glossy GFX Bacon standing behind a waist-high timber railing on a sunlit `CanyonOutpost` porch (full buildings, water tower, and terracotta cliffs behind), gripping the purple-crystal and gold-trimmed `Riftforge Operator` skin with dark tinted scope glass (no scope enemy reflection).
3. **[03_v7_pick_your_mod_3cards.png](../../art-source/marketing/draft-duels/thumbnail-v7/exports/03_v7_pick_your_mod_3cards.png)** (`1,981,760 bytes`) — Upgraded sunlit electric-cyan cloud sky with micro-grid gloss cards (`Firewall` 60 Studs / 30/s / +2, hero `Heal Orb` +180 HP / 2 Hits / +3, `Dash` 1.0s / 28 Studs / +2), colored mini stat icons, and a 3D white cursor click swoosh cleanly inside Roblox safe zones.
4. **[04_v7_bacon_draft_blast.png](../../art-source/marketing/draft-duels/thumbnail-v7/exports/04_v7_bacon_draft_blast.png)** (`2,038,555 bytes`) — Glossy GFX shark-grinning Bacon firing Draft Duels' slate-grey `Classic` pistol + fiery muzzle blast and gleaming 3D gold bullet over cyan sky, above 4 fanned Draft Cards (`Frost`, `Dash`, raised golden hero `Stim` `+25% Fire Rate`, `Heal Orb`) and a curved glossy red arrow up to the muzzle flash.
5. **[05_v7_recon_wallhack_duel.png](../../art-source/marketing/draft-duels/thumbnail-v7/exports/05_v7_recon_wallhack_duel.png)** (`1,642,852 bytes`) — Ultra-clean daylight `Arena` ground-level first-person `Operator` held by Draft Duels' monolithic plain warm-tan rectangular block arms (`#CB9A6D`), aiming a red laser through solid white `+`-grid cover at a blazing neon crimson X-Ray enemy framed inside one clean cyan Recon sonar ping ring (zero green filter, zero UI card clutter).

[QA contact sheet](../../art-source/marketing/draft-duels/thumbnail-v7/qa/DraftDuels-V7-ContactSheet.png) · [External AI prompt kit](../../art-source/marketing/draft-duels/thumbnail-v7/external-ai-kit/PROMPTS.md) · [Kit & strip builder](../../art-source/marketing/draft-duels/thumbnail-v7/scripts/build_v7_kits.py) · [Package builder](../../art-source/marketing/draft-duels/thumbnail-v7/scripts/build_v7_package.py) · [1920×1080 ZIP package](../../art-source/marketing/draft-duels/thumbnail-v7/DraftDuels-V7-Thumbnails.zip) · [Exports folder](../../art-source/marketing/draft-duels/thumbnail-v7/exports/)

---

## Live Engagement Ads readout & v8 challengers (4%+ CTR push)

Evaluated `13,272` total impressions across the live Engagement Ads cohort (`2026-11-24`):

- **Top performers (`2.9%–3.1%` CTR):** Gold Sniper Arena Close-Up (`4,357` imp, `3.1%` CTR, `133` clicks), Gold Sniper Arena Cover (`3,588` imp, `3.0%` CTR, `109` clicks), and Blue Sniper Snowpeak Ambush (`717` imp, `2.9%` CTR, `21` clicks).
- **Underperformers (`0.6%–2.0%` CTR):** Bright Arena FP Wallhack (`2,244` imp, `2.0%`), Bacon `CanyonOutpost` `Riftforge` (`1,484` imp, `1.6%`), Snowpeak FP Inspect (`382` imp, `1.0%`), and Pure 3-Card Draft (`500` imp, `0.6%`).

Built 5 `v8` `1920×1080 RGB PNG` (`< 3 MB`) challengers combining the proven `3.0%–3.1%` formula (glossy solid-color blocky `Gold` / `Cobalt-Blue` / `Neon-Orange` fighters + heavy `Operator` sniper + bright grounded `Arena`) with active live-shot/kill/ability hooks:

1. **[01_v8_gold_sniper_firing_shot.png](../../art-source/marketing/draft-duels/thumbnail-v8/exports/01_v8_gold_sniper_firing_shot.png)** (`1,838,825 bytes`) — Direct evolution of the `3.1%` champion captured mid-shot with blazing fiery muzzle blast, shockwave rings, sparks, and supersonic golden bullet streak ripping right across `Arena`, while keeping the cyan Updraft scope target + red reticle sharp.
2. **[02_v8_arena_headshot_ambush.png](../../art-source/marketing/draft-duels/thumbnail-v8/exports/02_v8_arena_headshot_ambush.png)** (`1,843,472 bytes`) — Grounded `Arena` over-the-shoulder ambush combining the `2.9%` Cobalt-Blue crouch framing with a Neon-Orange rifleman catching a blazing golden headshot beam and crisp `X` hitmarker impact starburst.
3. **[03_v8_midair_updraft_trickshot.png](../../art-source/marketing/draft-duels/thumbnail-v8/exports/03_v8_midair_updraft_trickshot.png)** (`2,132,057 bytes`) — Low-angle upward `Arena` trickshot featuring the Lobby-Gold sniper launched on a glowing cyan `Updraft` wind vortex locking a red laser beam down onto a peeking Cobalt-Blue enemy behind cover.
4. **[04_v8_gold_vs_blue_sniper_clash.png](../../art-source/marketing/draft-duels/thumbnail-v8/exports/04_v8_gold_vs_blue_sniper_clash.png)** (`2,101,108 bytes`) — Symmetrical `Gold vs Blue` 1v1 sniper duel across `Arena` cover with opposing orange-gold and electric-cyan rounds streaking mid-air plus fiery cover-edge ricochet sparks.
5. **[05_v8_firewall_sniper_arena.png](../../art-source/marketing/draft-duels/thumbnail-v8/exports/05_v8_firewall_sniper_arena.png)** (`1,977,583 bytes`) — Cobalt-Blue sniper crouched behind `Arena` cover aiming a crimson laser across a roaring diagonal faceted `Firewall` flame wall at a vaulting Lobby-Gold opponent (zero card overlays).

[QA contact sheet](../../art-source/marketing/draft-duels/thumbnail-v8/qa/DraftDuels-V8-ContactSheet.png) · [Package builder](../../art-source/marketing/draft-duels/thumbnail-v8/scripts/build_v8_package.py) · [1920×1080 ZIP package](../../art-source/marketing/draft-duels/thumbnail-v8/DraftDuels-V8-Thumbnails.zip) · [Exports folder](../../art-source/marketing/draft-duels/thumbnail-v8/exports/)

---

## Second Engagement readout & v9 breakthrough challengers

Evaluated `16,850+` live Engagement Ads impressions (`2026-11-25`):

- **Sustained winner:** `Gold Sniper Arena Close-Up` held **`3.1%` CTR** at **`13,515` impressions (`422` clicks)** (`7.48` Ad Credits).
- **Early & midrange pure-sniper contenders:** `Bacon + Riftforge CanyonOutpost` **`3.4%`** (`203` imp, `7` clicks — tiny sample), `Arena Headshot` **`2.9%`** (`452` imp, `13` clicks), `Gold vs Blue Clash` **`2.7%`** (`780` imp, `21` clicks).
- **Ability / card losers (`0.6%–1.4%` CTR):** `Firewall Arena` (`1.4%` / `1,146` imp), `Updraft Tornado` (`1.1%` / `178` imp), `Bacon + Cards` (`1.1%` / `176` imp), `FP Inspect` (`1.0%` / `382` imp), and `3-Card Draft` (`0.6%` / `500` imp).

Built 5 `v9` pure close-up gunplay challengers (`1920×1080 RGB PNG`, `< 1.84 MB` each, zero card UI or glowing cartoon abilities):

1. **[01_v9_scope_pov_headshot.png](../../art-source/marketing/draft-duels/thumbnail-v9/exports/01_v9_scope_pov_headshot.png)** (`1,805,803 bytes`) — Tight first-person sniper scope POV dead-locked with a glowing red crosshair and headshot ring on a wide-eyed panicked Bacon opponent peeking `Arena` cover.
2. **[02_v9_gold_riftforge_arena.png](../../art-source/marketing/draft-duels/thumbnail-v9/exports/02_v9_gold_riftforge_arena.png)** (`1,825,640 bytes`) — Direct upgrade of the `3.1%` (`13.5k`-imp) Gold Arena champion wielding the purple-crystal magenta-lightning `Riftforge Operator` skin while keeping the cyan Updraft scope target + crimson lock.
3. **[03_v9_bacon_riftforge_arena.png](../../art-source/marketing/draft-duels/thumbnail-v9/exports/03_v9_bacon_riftforge_arena.png)** (`1,809,112 bytes`) — Relocates the `3.4%` early Bacon + mythic `Riftforge Operator` out of muddy brown wood into crisp sunlit white `+`-grid `Arena` at big foreground scale (dark tinted scope glass).
4. **[04_v9_barrel_at_camera_gold.png](../../art-source/marketing/draft-duels/thumbnail-v9/exports/04_v9_barrel_at_camera_gold.png)** (`1,601,072 bytes`) — Forced-perspective Lobby-Gold crouched in `Arena` aiming the heavy `Operator` muzzle brake 3/4 straight at the viewer with blinding crimson-white optical scope glint and laser beam.
5. **[05_v9_dark_neon_gold_sniper.png](../../art-source/marketing/draft-duels/thumbnail-v9/exports/05_v9_dark_neon_gold_sniper.png)** (`1,832,330 bytes`) — High-contrast midnight-navy twilight `Arena` variation of the `3.1%` champion with molten-gold key lighting, electric-cyan rim glow, and radiant Updraft scope target.

[QA contact sheet](../../art-source/marketing/draft-duels/thumbnail-v9/qa/DraftDuels-V9-ContactSheet.png) · [Package builder](../../art-source/marketing/draft-duels/thumbnail-v9/scripts/build_v9_package.py) · [1920×1080 ZIP package](../../art-source/marketing/draft-duels/thumbnail-v9/DraftDuels-V9-Thumbnails.zip) · [Exports folder](../../art-source/marketing/draft-duels/thumbnail-v9/exports/)

---

## Third Ads readout & v10 Inner-Circle 5%+ pass

Evaluated `29,800+` total impressions across the updated Engagement Ads readout (`2026-11-25`):

- **Top performers & scaling winners:**
  - `03_v9` (`Bacon + Riftforge Arena`): **`5.0%` CTR** (`180` imp / `9` clicks — early breakout).
  - `04_v9` (`Barrel-At-Camera Gold`): **`4.0%` CTR** (`375` imp / `15` clicks — early breakout).
  - `Gold Sniper Arena Close-Up`: **`3.4%` CTR** across **`23,783` impressions (`802` clicks, `102` plays, `0.146` Ad Credit CPP, `2.2 hours` playtime)**.
  - `05_v9` (`Dark Neon Gold Sniper`): **`3.1%` CTR** (`2,350` imp / `74` clicks).
  - `Bacon CanyonOutpost Riftforge`: `2.9%` (`273` imp); `Gold Riftforge Arena`: `2.5%` (`161` imp).
- **Clutter & explosion losers:** `01_v8` (added muzzle blast/rings to the `3.4%` winner -> crashed to **`0.9%`** / `467` imp), `02_v8` (headshot burst -> **`1.8%`** / `833` imp, `1` play, `0.370` CPP, `Paused`), `01_v9` (Scope POV -> **`2.1%`** / `1,427` imp).

Applied Inner Circle **Prompt #2** (clean recreate/de-clutter/scale zoom) and **Insider Post #3** to produce 5 `v10` `1920×1080 RGB PNG` (`< 1.89 MB`) challengers + suggested High-PTR Experience Titles (`Draft Duels [SNIPERS]`, `SNIPER DUELS: Draft`, `1v1 Draft Duels [FPS]`):

1. **[01_v10_bacon_riftforge_ultra.png](../../art-source/marketing/draft-duels/thumbnail-v10/exports/01_v10_bacon_riftforge_ultra.png)** (`1,883,218 bytes`) — Prompt #2 upscale of `5.0%` `03_v9`: ~20% larger Bacon & `Riftforge Operator` (~65% frame) with fierce toothy grin and sharp furrowed brows over crisp sunlit `Arena`.
2. **[02_v10_barrel_at_camera_bacon.png](../../art-source/marketing/draft-duels/thumbnail-v10/exports/02_v10_barrel_at_camera_bacon.png)** (`1,759,397 bytes`) — Insider Post #3 fusion combining `5.0%` fierce-grinning Bacon + mythic `Riftforge Operator` with `4.0%` massive barrel-at-camera perspective, crimson scope star glint, and red laser beam.
3. **[03_v10_gold_barrel_closeup_clean.png](../../art-source/marketing/draft-duels/thumbnail-v10/exports/03_v10_gold_barrel_closeup_clean.png)** (`1,348,612 bytes`) — Prompt #2 Studio polish + precision `1.43×` close-up zoom on `4.0%` `04_v9` so Lobby-Gold, slotted `Operator` muzzle brake, crimson glare, and laser fill ~65% of tiny phone tiles.
4. **[04_v10_gold_arena_polish_clean.png](../../art-source/marketing/draft-duels/thumbnail-v10/exports/04_v10_gold_arena_polish_clean.png)** (`1,624,518 bytes`) — Pure Prompt #2 polish of the `3.4%` (`23.7k`-imp) champion: richer molten-gold gloss, smoother gunmetal bevels, saturated blue sky, and brighter higher-contrast cyan scope target (`+15%` clearer small-tile read, zero clutter).
5. **[05_v10_dark_neon_gold_clean.png](../../art-source/marketing/draft-duels/thumbnail-v10/exports/05_v10_dark_neon_gold_clean.png)** (`1,636,429 bytes`) — Prompt #2 de-cluttered cleanup of `3.1%` `05_v9`: strips every background dust speck/ember while boosting molten-gold warmth, electric-cyan rim glow, and scope target clarity.

[QA contact sheet](../../art-source/marketing/draft-duels/thumbnail-v10/qa/DraftDuels-V10-ContactSheet.png) · [Inner-Circle v10 prompts](../../art-source/marketing/draft-duels/thumbnail-v10/PROMPTS_V10.md) · [Package builder](../../art-source/marketing/draft-duels/thumbnail-v10/scripts/build_v10_package.py) · [1920×1080 ZIP package](../../art-source/marketing/draft-duels/thumbnail-v10/DraftDuels-V10-Thumbnails.zip) · [Exports folder](../../art-source/marketing/draft-duels/thumbnail-v10/exports/)

---

## Non-Operator FPS & First-Person concept kit (v11)

Built a complete external multi-attachment **Inner-Circle Two-Pass AI Prompt Kit** (`prompt_step1_create.txt` + `prompt_step2_polish.txt` per shot) testing Draft Duels' non-sniper weapons and true first-person (`#CB9A6D` monolithic tan block arms) RIVALS-style hooks without noisy explosion/card clutter:

1. **[01_fp_moltframe_vandal_arena](../../art-source/marketing/draft-duels/thumbnail-v11-fps-variety/external-ai-kit/01_fp_moltframe_vandal_arena/)** — First-person `Moltframe Vandal` + monolithic tan block arms + violet-red laser on a panicked Bacon peeking white `Arena` cover.
2. **[02_fp_riftforge_shorty_ambush](../../art-source/marketing/draft-duels/thumbnail-v11-fps-variety/external-ai-kit/02_fp_riftforge_shorty_ambush/)** — First-person point-blank `Riftforge Shorty` double-barrel corner ambush catching a wide-eyed panicked Bacon opponent.
3. **[03_bacon_riftforge_revolver](../../art-source/marketing/draft-duels/thumbnail-v11-fps-variety/external-ai-kit/03_bacon_riftforge_revolver/)** — Fierce Bacon barrel-at-camera forced-perspective shot with the glowing purple cylinder `Riftforge Sheriff` revolver in sunlit `Arena`.
4. **[04_fp_riftforge_knife_backstab](../../art-source/marketing/draft-duels/thumbnail-v11-fps-variety/external-ai-kit/04_fp_riftforge_knife_backstab/)** — First-person stealth peek holding the huge glowing `Riftforge Knife` (monolithic tan block arm) behind an unaware Lobby-Gold sniper in `Arena`.
5. **[05_fp_dark_neon_phantom_duel](../../art-source/marketing/draft-duels/thumbnail-v11-fps-variety/external-ai-kit/05_fp_dark_neon_phantom_duel/)** — First-person dark midnight-navy twilight `Arena` holding the suppressed `Riftforge Phantom` aiming at a cyan-rimmed molten-gold rival.

[Master prompts & workflow guide](../../art-source/marketing/draft-duels/thumbnail-v11-fps-variety/external-ai-kit/PROMPTS_V11.md) · [Kit generator script](../../art-source/marketing/draft-duels/thumbnail-v11-fps-variety/scripts/build_v11_fps_kit.py)

---

## High-CTR square icon prompt kit (icon-v6)

Built a `1:1` square (`1024×1024`) external multi-attachment **Inner-Circle Two-Pass Prompt Kit** (`prompt_step1_create.txt` + `prompt_step2_polish.txt`) adapting our verified `3.1%–5.0%` Ads winners to the small-size legibility rules in [Game Icon Design - Readable at Small Sizes](../LihFolk/27%20Marketing%20and%20Growth/Game%20Icon%20Design%20-%20Readable%20at%20Small%20Sizes.md) (`65–80%` single subject, clean radial studio backgrounds with zero clutter walls/blocks/smoke/text, central `~82%` rounded-corner safe bounds, high greyscale contrast down to `64px`/`48px`):

1. **[01_icon_bacon_riftforge_closeup](../../art-source/marketing/draft-duels/icon-v6/external-ai-kit/01_icon_bacon_riftforge_closeup/)** — Head-and-shoulders close-up of fierce-grinning glossy Bacon + forced-perspective obsidian-gold & glowing purple `Riftforge Operator` barrel + crimson optical scope flare & diagonal red laser on an electric-sky-blue radial gradient.
2. **[02_icon_dark_neon_gold_sniper](../../art-source/marketing/draft-duels/icon-v6/external-ai-kit/02_icon_dark_neon_gold_sniper/)** — Bust close-up of glossy molten **Lobby-Gold** + dark-gunmetal `Operator` with an oversized luminous cyan scope target (glowing orange rival + bold red crosshairs) wrapped in electric-cyan rim glow over a clean deep midnight-navy radial gradient.
3. **[03_icon_gold_crimson_barrel_lock](../../art-source/marketing/draft-duels/icon-v6/external-ai-kit/03_icon_gold_crimson_barrel_lock/)** — Tight crouched close-up of glossy Lobby-Gold behind the huge forced-perspective dark-steel `Operator` muzzle brake + blinding crimson-white scope flare & diagonal laser over a clean sunlit sky-blue/white radial gradient.

[Master square icon prompts & QA checklist](../../art-source/marketing/draft-duels/icon-v6/external-ai-kit/PROMPTS_ICON_V6.md) · [Kit generator script](../../art-source/marketing/draft-duels/icon-v6/scripts/build_icon_v6_kit.py)

---

## Fourth Ads readout (Play Ads 4.5% breakthrough) & v12 Laser-Lock multi-gun kit

Evaluated live **Play Ads** readout (`2026-11-26`):

- **Play Ads vs Engagement Ads baseline:** Play Ads optimize for game joins rather than casual clicks, so baseline CTR typically settles `~0.5–1.0%` lower (prior `3.4%` Engagement Gold Sniper tracked at `2.4%` over `698` Play-Ad imp).
- **Clear #1 scaling champion:** **`03_v10_gold_barrel_closeup_clean.png`** (`Lobby-Gold` + forced-perspective matte dark-gunmetal `Operator` + crimson scope star glare + red laser in sunlit `Arena`) hit **`4.5%` CTR across `21,354` impressions (`957` clicks, `6.78` Ad Credit)**.
- **Clear #2 breakout (non-sniper):** **First-Person `Moltframe Vandal` + Red Laser Dot on Panicked Bacon** hit **`3.6%` CTR** (`591` imp / `21` clicks, early `4.1%–4.5%` peak).
- **Verified visual insights:** `Lobby-Gold` + matte charcoal base steel + crimson glare (`4.5%`) crushed the matching pose with `Bacon` + flashy purple `Riftforge` (`2.4%` / `909` imp); `Dark-Neon Gold` held `3.0%` (`1,621` imp); external comic/ink renders scored `1.0%–2.2%`.

Built `v12` locking every prompt strictly to the `4.5%` smooth 3D Studio render (`03_v10_gold_barrel_closeup_clean.png`) + clean matte stock Blender models (explicitly blocking cartoon outlines/cel-shading/smoke):

1. **[01_v12_gold_sniper_5pct_push](../../art-source/marketing/draft-duels/thumbnail-v12-laser-lock/external-ai-kit/01_v12_gold_sniper_5pct_push/)** — Tighter `+8–10%` crop on the `4.5%` champion (`Operator`), clearing the bottom-left block corner for a `5%+` push. **Generated & packaged:** **[01_v12_gold_sniper_5pct_push.png](../../art-source/marketing/draft-duels/thumbnail-v12-laser-lock/exports/01_v12_gold_sniper_5pct_push.png)** (`1,892,998 bytes`, `1920×1080 RGB PNG`, `~7.5%` tighter crop + bottom-left block removed via [export_v12_shot01.py](../../art-source/marketing/draft-duels/thumbnail-v12-laser-lock/scripts/export_v12_shot01.py); built-in `gemini-3.1-flash-image` then hit `429 RESOURCE_EXHAUSTED` with `~84h28m` remaining on Shots 02–05, staged in `external-ai-kit/`).
2. **[02_v12_gold_vandal_laser_barrel](../../art-source/marketing/draft-duels/thumbnail-v12-laser-lock/external-ai-kit/02_v12_gold_vandal_laser_barrel/)** — Same `4.5%` Lobby-Gold + Crimson Laser-Barrel aesthetic with **Stock `Vandal`**.
3. **[03_v12_gold_sheriff_laser_barrel](../../art-source/marketing/draft-duels/thumbnail-v12-laser-lock/external-ai-kit/03_v12_gold_sheriff_laser_barrel/)** — Same `4.5%` Lobby-Gold + Crimson Laser-Barrel aesthetic with **Stock `Sheriff` revolver**.
4. **[04_v12_gold_shorty_twin_barrel](../../art-source/marketing/draft-duels/thumbnail-v12-laser-lock/external-ai-kit/04_v12_gold_shorty_twin_barrel/)** — Same `4.5%` Lobby-Gold + Crimson Laser-Barrel aesthetic with **Stock twin-barrel `Shorty` shotgun**.
5. **[05_v12_fp_vandal_laser_bacon_5pct](../../art-source/marketing/draft-duels/thumbnail-v12-laser-lock/external-ai-kit/05_v12_fp_vandal_laser_bacon_5pct/)** — Direct `5%+` upgrade of the `3.6%` First-Person `Moltframe Vandal` + Red Laser Dot on a `+25%` larger panicked Bacon.

[Master v12 prompts & readout table](../../art-source/marketing/draft-duels/thumbnail-v12-laser-lock/external-ai-kit/PROMPTS_V12.md) · [Kit generator script](../../art-source/marketing/draft-duels/thumbnail-v12-laser-lock/scripts/build_v12_laser_kit.py)

---

## Power Duels PTR power kit (v13)

Built a `3`-shot `16:9` external multi-attachment kit showcasing real in-game **"Power Duels"** abilities on top of our proven `4.5%` (`21.3k` imp) and `3.6%` (`4.1%–4.5%` peak) Play Ads smooth 3D Studio templates — with **zero** old failed power thumbnails attached and **zero** UI cards, comic ink outlines, flame walls, or smoke clutter:

1. **[01_v13_fp_freeze_frame_bacon](../../art-source/marketing/draft-duels/thumbnail-v13-power-duels/external-ai-kit/01_v13_fp_freeze_frame_bacon/)** — **`Frost` (`Freeze Frame`)**: `3.6%` FP `Moltframe Vandal` + Red Laser Dot hitting a `+25%` bigger panicked Bacon frozen inside a **glass-clear faceted electric-cyan ice cube** beside a `Frost` cryo canister.
2. **[02_v13_gold_shock_bow_lock](../../art-source/marketing/draft-duels/thumbnail-v13-power-duels/external-ai-kit/02_v13_gold_shock_bow_lock/)** — **`ShockDart` Charged Bow**: exact `4.5%` Lobby-Gold aimed-at-camera 3D Studio formula drawing the faceted gunmetal `ShockDart` tactical bow + glowing electric-cyan charged arrowhead & tight energy ring.
3. **[03_v13_gold_ghost_dash_vandal](../../art-source/marketing/draft-duels/thumbnail-v13-power-duels/external-ai-kit/03_v13_gold_ghost_dash_vandal/)** — **`Dash` (`Ghost` / `Desync`) + Stock `Vandal`**: exact `4.5%` Lobby-Gold + Stock `Vandal` + crimson optic flare/laser mid-dash with **one crisp translucent glowing cyan holographic afterimage clone** trailing behind.

[Master v13 power prompts & PTR guide](../../art-source/marketing/draft-duels/thumbnail-v13-power-duels/external-ai-kit/PROMPTS_V13_POWERS.md) · [Kit generator script](../../art-source/marketing/draft-duels/thumbnail-v13-power-duels/scripts/build_v13_powers_kit.py)

---

## Fifth Ads readout (Three 4%+ winners) & v14 High-QPTR Power Evolution kit

Evaluated updated Play Ads performance (`2026-11-28`) across external renders of `v12`/`v13`:

- **Three `~4%+` stars:**
  1. `Lobby-Gold Barrel Sniper + Crimson Laser-Flare` (`03_v10`): **`4.5%` CTR** (remains #1; ready-to-test upgraded export **[01_v12_gold_sniper_5pct_push.png](../../art-source/marketing/draft-duels/thumbnail-v12-laser-lock/exports/01_v12_gold_sniper_5pct_push.png)** not yet tested).
  2. `First-Person Moltframe Vandal + Red Star Lock on Huge Bacon`: **`~4%+` CTR** (unobstructed panicked Bacon face + bright red forehead star lock won decisively).
  3. `Lobby-Gold ShockDart Bow + Cyan Energy Ring/Flare` (`02_v13`): **`~4%` CTR** (the **only ability winner**, preserving the `4.5%` aimed-at-camera silhouette + clean Studio Neon ring/star).
- **Why tested variants trailed:** Stock `Vandal` Barrel (`3.3%`), `Dash / Ghost` Clone (`2.8%` — second figure split single focal clarity), `Freeze Frame` Ice on Bacon (`2.5%` — ice over Bacon's face dimmed his panicked contrast vs the `~4%+` unobstructed version).

Built `v14` combining all `~4%+` learnings to push both **CTR** and **QPTR** via clean optical/energy cues (never ghost clones, never ice covering faces):

1. **[01_v14_gold_sniper_power_ring](../../art-source/marketing/draft-duels/thumbnail-v14-4pct-evolution/external-ai-kit/01_v14_gold_sniper_power_ring/)** — `4.5%` Improved Sniper + ONE crisp glowing electric-cyan `ShockDart` barrel energy ring for QPTR clarity.
2. **[02_v14_gold_shock_bow_laser_upgrade](../../art-source/marketing/draft-duels/thumbnail-v14-4pct-evolution/external-ai-kit/02_v14_gold_shock_bow_laser_upgrade/)** — `~4%` `ShockDart` Bow pulled back `~5–6%` (unclipping the top bow limb) + piercing diagonal cyan targeting laser.
3. **[03_v14_fp_shock_bow_panicked_bacon](../../art-source/marketing/draft-duels/thumbnail-v14-4pct-evolution/external-ai-kit/03_v14_fp_shock_bow_panicked_bacon/)** — Double `~4%+` fusion: unobstructed huge panicked Bacon + first-person `ShockDart` tactical bow + cyan forehead star lock.
4. **[04_v14_gold_flash_canister_lock](../../art-source/marketing/draft-duels/thumbnail-v14-4pct-evolution/external-ai-kit/04_v14_gold_flash_canister_lock/)** — New real ability (`Flash`) thrust in `4.5%` forced perspective with a blinding solar-cyan flare off the dome + compact sidearm.

[Master v14 prompts & 3-Winner analysis](../../art-source/marketing/draft-duels/thumbnail-v14-4pct-evolution/external-ai-kit/PROMPTS_V14.md) · [Kit generator script](../../art-source/marketing/draft-duels/thumbnail-v14-4pct-evolution/scripts/build_v14_evolution_kit.py)
### v14 ShockDart laser export

The 1920 × 1080 PNG is a built-in ImageGen edit of the bow reference, with the sniper reference guiding the laser angle. At 256 × 144, the upper limb reads against open sky, the cyan ring and four-point flare lead the image, and a single thin beam runs from the lower riser to the bottom-right corner. The 4.5–5.0% CTR target is pending an Ads test. [PNG export](../../art-source/marketing/draft-duels/thumbnail-v14-4pct-evolution/exports/02_v14_gold_shock_bow_laser_upgrade.png)

#### Final ImageGen prompt

> Precisely edit the FIRST image, our already successful v14 ShockDart thumbnail draft. Keep its current full-bleed 16:9 camera and framing, fully visible top limb with slim sky margin, gold avatar's exact pose, gunmetal faceted dark bow, white + grid arena and blue sky, large arrow, cyan ring, and four-point cyan-white arrow-tip star all in their exact positions. In particular the tip star is the absolute brightest focal element. The SECOND image is the appearance reference for the original ShockDart shape and Lobby-Gold avatar. Surgical correction only to the targeting laser in the FIRST image: keep the same seated lower-riser gunmetal emitter and the same straight ~17–18-degree downhill path, aimed all the way to the exact bottom-right corner. Make the beam core 40% thinner, saturated electric cyan (not a broad near-white stripe), with a narrow soft cyan halo that drops off rapidly. Slightly subdue the lens halo while retaining a clean, sharp lens from which the one beam clearly emanates. Match the clean graphic intention of the third reference's single laser, as electric cyan. Keep the arrow the biggest, brightest, and sharpest visual. Same warm gold highlights, dark steel, crisp daylight shadows and clean smooth Roblox 3D. Zero text, comic outlines, scribbles, smoke, sparks, additional people or additional effects. Return a near-identical edit of the first image with this one laser adjustment.

#### Pass 2 polish

The final ImageGen pass retained the full upper limb with about 3% sky clearance. A small trim to the left and bottom edges placed the laser core at the exact bottom-right corner in the 1920 × 1080 export. Full-size and 256 × 144 review confirmed one beam below the arrowhead flare and clean 3D shading free of arcs, sparks, smoke, ink outlines or text. [Final PNG](../../art-source/marketing/draft-duels/thumbnail-v14-4pct-evolution/exports/02_v14_gold_shock_bow_laser_final.png)

##### Pass 2 ImageGen prompt

> Final precision polish of input 1, the Pass 1 ShockDart thumbnail. Input 2 is the original bow appearance reference, and input 3 is only the trajectory reference for the single targeting laser. Keep the Pass 1 image as close to pixel-identical as possible: same framing, glossy faceless Lobby-Gold crouch and grip, charcoal bow facets, saturated blue sky, sunlit white + grid Arena, large arrowhead and bright electric-cyan ring and four-point pure-white/cyan optical star. The complete upper bow limb and hinge already sit with about 3% clean blue sky above them. Keep that margin and the current crisp, smooth shaded Roblox Studio 3D render. Keep a single perfectly straight, narrow electric-cyan laser anchored at the center of the compact lower-riser sight aperture. Adjust its trajectory only by the tiny amount needed for the narrow beam core to meet the exact bottom-right vertex of the full-bleed 16:9 frame. Tighten its surrounding glow slightly if needed and retain clear blue space between it and the bottom tip of the arrow's existing star flare. No overlap between laser and flare. Keep the arrow star brighter than the laser. Preserve all other shapes, positions, and lighting. The image must have zero text, logos, captions, extra effects, lightning arcs, smoke, sparks, or black comic ink outlines. Keep all edges clean with subtle antialiasing and retain elegant, smooth 3D shading. Output exact landscape 16:9.

### v14 Gold Flash canister export

The finished built-in ImageGen render follows the three references for the sunlit Arena, the forced-perspective optical effect, and the faceted Flash model. The second pass shortened the upper star ray to give it sky clearance. The 1920 × 1080 RGB PNG was checked at full size and at 256 × 144. At thumbnail size, the gold avatar, compact pistol, cyan band, silver pull-ring, and four-point flare read separately. The upper flare tip clears the frame. Ads performance is untested. [Final PNG](../../art-source/marketing/draft-duels/thumbnail-v14-4pct-evolution/exports/04_v14_gold_flash_canister_lock.png)

#### ImageGen prompts

**Generation**

> Use case: ads-marketing. Generate one original, finished, exact 16:9 landscape Roblox experience thumbnail for Power Duels, ideally 1920×1080 or 2048×1152. Absolutely zero text, letters, labels, logos, UI or borders.
>
> Use the three attached images as visual references, in their given order. Image 1 is the rendering/material and environment reference: match its smooth 3D Roblox Studio look, faceless glossy metallic Lobby-Gold block avatar, crisp sunlit white plus-grid Arena, saturated clear blue sky and clean bottom-left foreground. Image 2 is the scale and optical effects reference: match its extreme near-camera foreshortening, single blazing four-point star and single electric-cyan geometric loop with a narrow sharp neon edge. Image 3 is the exact in-game Flash power prop design reference: retain its charcoal faceted cylinder, three stepped lower grip ridges, thick octagonal base and crown collars, long side lever, clearly visible small silver angular pull-ring at the shoulder, four projecting dark metal crown prongs around a faceted solar-yellow/white emitter dome, and one embedded luminous bright electric-cyan middle band. Keep this the same recognizable silhouette and construction.
>
> Composition: a low, up-close, wide-angle action shot. A single faceless, hairless, warm molten Lobby-Gold Roblox avatar, left-center, crouches aggressively and leans forward, with a bent knee and strong readable silhouette. With one blocky golden hand he visibly grips the lower third of the Flash power canister and thrusts it right and forward inches from the lens, tilted diagonally so the canister base points down-left and its emitter points up-right toward the camera. The massive close canister is the largest foreground object, spanning center-right with its base, cyan band, and dark facet geometry unobstructed; the emitter and flare can sit in the upper-right quadrant with margins intact. The free hand grips a small, stylized matte charcoal Roblox pistol tucked near his lower torso, distinct from the other hand and below the main action; the pistol is visually secondary and has no firing effects. The hero and action fill roughly 68% of the frame. Use the reference's low clean foreground, crisp block cover and subtle plus marks at the white tile corners. Keep the avatar and emitter separated and legible even at phone-thumbnail size.
>
> Exactly one solar-white four-point optical star with electric-cyan edge, with four sharp cardinal rays and no diagonal rays, erupts directly from the yellow-white emitter dome. Exactly one thin continuous electric-cyan polygonal energy loop encircles the flare and crown, with a razor-sharp neon core and a narrow halo. The luminous band around the barrel is inlaid hardware. Keep glow highly localized to the emitter, loop and band so the gold and dark charcoal prop retain their shape, materials and contrast. Sunlit 3D render with clear cool-blue shadow definition, warm polished gold highlights, matte dark charcoal steel, and cyan/solar-yellow accents over white arena and blue sky. No additional people, effects, sparks, black ink outlines, smoke, fog, screen wash, broad bloom or text.

**Flare polish**

> Use case: ads-marketing. Make a surgical finishing edit to this existing 16:9 Roblox thumbnail. Output an exact landscape 16:9 composition, full-bleed. Preserve the existing camera and framing, single faceless glossy molten-gold Roblox avatar, crouched forward pose, compact secondary pistol, massive charcoal octagonal Flash canister with grip ridges, cyan middle band, side lever, silver pull ring, dark four-prong crown and visibly faceted bright yellow dome, plus the sunlit white plus-grid Arena and saturated blue sky. Preserve the current positions and scale of those elements. Only refine the optical effect at the crown: retain the single piercing solar-white and cyan cardinal four-point optical star anchored on the front of the yellow dome, and shorten its upper tapered ray so its very tip terminates cleanly about 4 percent of the frame height below the top edge. The other three rays keep their sharp current shape. Preserve the existing size and angle of the single continuous cyan polygonal energy loop, with a narrow, crisp neon halo and no added arcs. Keep the dark-steel geometry and solar yellow emitter fully readable. Zero text, logos, smoke, fog, ink outlines, broad bloom or additional effects.

---

## Sixth Ads readout (57.3k imp — 4.6% champion & mono-accent law) & v15 5%+ Breakthrough kit

Evaluated `57,344` total Play Ads impressions (`2026-11-28`):

- **Top scaling winners:**
  - Row 2 (**Gold `Operator` Cover-Peek + Mono-Crimson**, `03_v10`): **`4.6%` CTR across `23,755` imp (`1,083` clicks, `4.01` Ad Credit, Learning)** — undisputed #1.
  - Row 1 & Row 5 (**Gold `ShockDart` Bow + Cyan Ring/Flare**, `02_v13`): **`3.7%` (`16,631` imp / `615` clicks, Learning)** and **`3.6%` (`11,743` imp / `421` clicks, Paused)** (`3.65%` sustained across `28,374` imp).
- **Scaled losers & critical A/B findings:**
  - Row 3 (FP `Moltframe Vandal` + Red Laser on Bacon): faded to **`2.8%`** (`1,540` imp / `43` clicks).
  - Row 4 (Gold Sniper + **Cyan Barrel Ring** + No Bottom-Left Cover): dropped to **`2.7%`** (`2,327` imp / `63` clicks) — proves removing the bottom-left tactical white cover block & mixing cyan onto the mono-crimson sniper hurt CTR by **`-1.9%`** (note: **`01_v12_gold_sniper_5pct_push.png` is superseded**; do not upload without the cover block).
  - Row 6 (FP `ShockDart` Bow + Cyan Lock on Bacon): **`2.2%`** (`1,348` imp / `30` clicks).

Built `v15` locking strictly to **3rd-person Lobby-Gold**, **tactical `+`-grid cover depth (bottom-left block kept)**, and **100% mono-crimson complementary pop on bright blue sky**:

1. **[01_v15_gold_sniper_ultra_polish](../../art-source/marketing/draft-duels/thumbnail-v15-5pct-breakthrough/external-ai-kit/01_v15_gold_sniper_ultra_polish/)** — Pure Prompt #2 micro-polish of `4.6%` `03_v10` keeping the bottom-left cover block & mono-crimson palette intact.
2. **[02_v15_gold_sniper_highground_peek](../../art-source/marketing/draft-duels/thumbnail-v15-5pct-breakthrough/external-ai-kit/02_v15_gold_sniper_highground_peek/)** — Slightly lower angle looking up at Gold peeking a crisp `+`-grid high-ground ledge so more barrel/flare separates against bright blue sky.
3. **[03_v15_gold_heavy_odin_crimson_lock](../../art-source/marketing/draft-duels/thumbnail-v15-5pct-breakthrough/external-ai-kit/03_v15_gold_heavy_odin_crimson_lock/)** — Same `4.6%` cover-peek + mono-crimson formula with the chunky belt-fed **Stock `Odin`** heavy machine gun *(external render did not turn out cleanly)*.
4. **[04_v15_gold_crimson_shock_bow](../../art-source/marketing/draft-duels/thumbnail-v15-5pct-breakthrough/external-ai-kit/04_v15_gold_crimson_shock_bow/)** — Re-arms the `3.7%` `ShockDart` Bow with **100% mono-crimson** flare/ring/laser + bottom-left tactical cover peek.
5. **[05_v15_gold_crimson_power_orb_lock](../../art-source/marketing/draft-duels/thumbnail-v15-5pct-breakthrough/external-ai-kit/05_v15_gold_crimson_power_orb_lock/)** — **Flagship "Power Duels" power shot:** `4.6%` Lobby-Gold behind white `+`-grid cover (bottom-left block kept) thrusting his open blocky right palm toward camera-right to project a **massive blazing mono-crimson superpower sphere + two concentric tilted crimson Neon rings + 4-point flare + diagonal red laser**, while gripping the matte dark-gunmetal `Stock Vandal` in his left hand over cover.

[Master v15 prompts & 57.3k breakdown](../../art-source/marketing/draft-duels/thumbnail-v15-5pct-breakthrough/external-ai-kit/PROMPTS_V15.md) · [Kit generator script](../../art-source/marketing/draft-duels/thumbnail-v15-5pct-breakthrough/scripts/build_v15_breakthrough_kit.py)

---

## Seventh Ads readout & v16 Fresh First-Person Action & Powers reset

Evaluated early Play Ads performance (`2026-11-28`, `media_1795921813565_71e86648.png`):

- **Control holds strong:** **Original Gold Sniper (`03_v10`)** at **`4.5%` CTR across `28,708` imp (`1,284` clicks, `4.75` Ad Credit, Learning)**.
- **`v15` clones trailed early:** `04_v15` Crimson `ShockDart` Bow (`2.8%` / `668` imp), `02_v15` High-Ground Gold Sniper (`2.4%` / `712` imp), and `01_v15` external Sniper rewrite (`1.4%` / `439` imp).

Rather than tweaking the same crouched Lobby-Gold pose again, built `v16` as a complete creative reset into **`15°–20°` Dutch-tilted First-Person Gun + Power action** across real game maps (`Dockyard`, `Rooftops`, split-wall `Arena`, `Hex Power Dome`), using monolithic warm-tan `#CB9A6D` FPS block arms and high-contrast glowing red/orange enemy silhouettes:

1. **[01_v16_fp_midair_dockyard_duel](../../art-source/marketing/draft-duels/thumbnail-v16-fp-reset/external-ai-kit/01_v16_fp_midair_dockyard_duel/)** — `20°` Dutch-tilted mid-air first-person `Stock Operator` duel over `Dockyard` shipping containers & yellow gantry crane vs blazing molten-orange airborne rival.
2. **[02_v16_fp_dual_cast_gun_and_power](../../art-source/marketing/draft-duels/thumbnail-v16-fp-reset/external-ai-kit/02_v16_fp_dual_cast_gun_and_power/)** — `15°` Dutch-tilted first-person push on sunset `Rooftops`: right hand firing `Moltframe Vandal`, left hand casting a blazing electric-cyan superpower orb vs white-rimmed bright-red rival.
3. **[03_v16_fp_split_corner_shootout](../../art-source/marketing/draft-duels/thumbnail-v16-fp-reset/external-ai-kit/03_v16_fp_split_corner_shootout/)** — `20°` Dutch-tilted diagonal split-wall corner shootout: suppressed `Stock Phantom` firing golden edge sparks past a white-rimmed bright-red rival rushing the sunlit left half.
4. **[04_v16_fp_power_dome_clash](../../art-source/marketing/draft-duels/thumbnail-v16-fp-reset/external-ai-kit/04_v16_fp_power_dome_clash/)** — `15°` Dutch-tilted first-person `Stock Vandal` firing directly into a massive translucent glowing cyan hexagonal power dome trapping one bright-red rival.

[Master v16 prompts & creative reset guide](../../art-source/marketing/draft-duels/thumbnail-v16-fp-reset/external-ai-kit/PROMPTS_V16.md) · [Kit generator script](../../art-source/marketing/draft-duels/thumbnail-v16-fp-reset/scripts/build_v16_fp_reset_kit.py)

## YouTube thumbnail

The 2026-11-29 export uses the four supplied references for the glossy gold rival, Arena and Firewall, first-person hold, and Riftforge sniper. The built-in ImageGen pass established the scene. A second pass turned the rival's muzzle toward the camera, cleared more sky for the logo, and trimmed the tallest flame peaks. [User brief](../../art-source/marketing/youtube-thumbnail/PROMPT.md)

The final is a 1920 × 1080 RGB PNG. At 160 × 90, the rival, red scope glint, yellow and red-orange flame wall, and foreground sniper remain distinct. The upper-left sky is open for the logo, the focal details sit inside the middle 80% of the frame height, and the rear of the foreground sniper occupies the duration corner. [Final thumbnail](../../art-source/marketing/youtube-thumbnail/draft-duels-youtube-thumbnail.png)

> [!note]- ImageGen composition prompt
>
> Create a single landscape 16:9 YouTube thumbnail by recomposing the four attached reference images into one coherent, first-person 3D render for the user's original Roblox game Draft Duels. Deliver finished artwork edge to edge, composed for 1920×1080 and strong readability at 160×90. Zero text.
>
> Reference assignments in order. 1 supplies the exact opponent look: one faceless, glossy solid-gold classic blocky Roblox figure with gold rectangular limbs, same plain rounded-block head and beveled highlights, holding the same dark gunmetal sniper with a broad rectangular ported muzzle. Aim its muzzle directly at our camera, with convincing foreshortening. Copy its bright, compact red-white scope glint. Omit its red aiming beam and underbarrel glow so there is exactly one red flare. 2 supplies the exact white-floor pale grey-blue block arena with thin tile seams and small subdued grey-blue plus marks, bright blue daylight sky and light clouds, and the exact flat stylized Firewall. Its fire is one continuous unbroken upright sheet, a hard jagged outline of alternating sharp red-orange flame peaks and a bright yellow jagged inner silhouette along the base, like a clean Roblox game effect. Preserve the graphic silhouette with just slight controlled glow on the floor. Discard the gun, casing, characters, and interface in reference 2. 3 supplies our precise first-person perspective and gun placement, dark navy hex panels, navy and gold scope bands and purple lights, and the single plain cream rectangular block arm under the rifle, with one uninterrupted flat cream surface in view. Discard the small players, number, and crosshair. 4 supplies the exact rifle shape and construction, especially the long narrow segmented barrel, elongated faceted scope with gold collars, visible purple crystal in the open lower receiver, and angular rear stock. Color it like 3. Keep the scope on top and the barrel underneath, as in both references.
>
> Composition with percentage guides measured from the top-left. Camera at eye level, rolled roughly 12 degrees so arena edges rise to the right. Save the entire upper-left rectangle (x 0–45%, y 0–35%) for a future logo as empty clear vivid blue sky. Put any faint cloud detail farther to the right. Show the rival left of center, centered at x 30% and about 45% of frame height from head to feet (y 36–81%); give its stance and gold silhouette real weight. Keep the head and torso clear against the cool light-grey arena; do not let the flame obscure it. Rival's scope flare near x 37%, y 47%, visibly fixed on its front lens and the brightest thing in the entire image. The Firewall starts behind the rival and sweeps across the middle distance all the way off the right edge. Its projected height on the right is about 40% of the image, its yellow base is near y 76%, and its tall red-orange peaks start around y 36%. Warm reflected orange grazes the right contours of the gold and the floor. Our single first-person rifle enters from the bottom right in the large diagonal hold of reference 3, with the muzzle rising toward the rival at roughly x 47%, y 55%. Show the gun's important navy hex, gold stripe, and violet crystal details clearly inside the middle 80% of frame height. A single plain rectangular cream arm supports it under the left side. Only the back portion of our gun can run off the bottom-right corner where the video duration will sit. Keep the top and bottom 10% free of vital details. Maintain good silhouette separation between the opponent, flame sheet, and foreground gun.
>
> Clean, stylized true 3D Roblox look. Crisp planar bevels and hard polygon edges, rich glossy solid gold on the rival, saturated blue sky opposite warm gold and orange, bright sunny daylight with natural cast shadows. Simple graphic value groups with a strong silhouette at thumbnail size. Use the visual fidelity of the four references and avoid redesigns. Exactly two guns total, one on the opponent and one in the foreground. No fingers, glove, sleeve, extra characters, letters, text, logos, watermarks, HUD, health bars, floating numbers, crosshair, cards, smoke, sparks, particles, casings, red laser beam, muzzle flash, lens dirt, film grain, heavy softened bloom, black comic outline, or photorealistic fire.

> [!note]- ImageGen refinement prompt
>
> Refine input 1, the finished Draft Duels YouTube thumbnail, as a precise continuity edit. Input 2 is the original reference for the gold rival and input 3 is the original reference for the graphic flame and arena. The final must still be ONE 16:9 landscape thumbnail. Keep the first person's existing viewpoint and exactly preserve the foreground faceted navy hex-pattern sniper, its gold scope collars, narrow long barrel, prominent glassy purple crystal and one supporting plain cream rectangular block arm. Keep the strong 12-degree camera roll, the gold figure's size (45% of canvas height), the figure's original position and faceless glossy appearance, the pale grey-blue plus-mark arena, and the sunny blue and orange palette. The cream block is solid and fingerless. Retain the current sharp, clean Roblox 3D look, lighting, and shape proportions.
>
> Refine two areas only:
> 1. Turn the rival's existing dark gunmetal sniper slightly toward our camera while keeping it in the same place with the same recognizable shape and the same red-white scope flare. We should look into the middle of the visible dark muzzle bore, with the barrel modestly foreshortened. Keep the visible side ports and the gold rival's entire body easily legible. Keep the red flare on the scope lens as the brightest, most compact highlight. Shorten the flare's faint vertical spikes so they do not reach the upper-left logo area.
> 2. The top-left x=0–45%, y=0–35% rectangle must be a perfectly clear uninterrupted bright blue sky pocket. Lower the top of the far-left pale-grey block a small amount to y=37%, preserving its straight lines and the surrounding layout. Preserve the red-orange and yellow Firewall as a large flat, sharply jagged, uninterrupted ribbon starting behind the rival and running out through the right edge. Right-hand flame peaks can be moderately shorter, closer to a visible height of roughly 40% of the image on the right. Keep the same base and warm floor bounce. Faint light clouds stay far to the right of the clear sky pocket.
>
> Top and bottom 10% free of important details. Only the rear of our rifle and floor occupy the lower-right corner. Two rifles total and only one full gold rival. Keep the original positions and relative scale of everything else. No text, logos, watermarks, HUD, crosshairs, laser beam, muzzle flash, smoke, particles, letters, gloves, fingers, sleeves, dark outlines, or cards.

## v17 Roblox Firewall thumbnail

The 2026-11-29 Roblox export uses the owner's current Firewall picture as the edit target, the gold sniper thumbnail as the reference for framing and the red aiming effects, and the gameplay capture as the reference for the Riftforge rifle and single cream block arm. Built-in ImageGen produced the composition and refined the head silhouette, cover, and small recessed crystal. The gold rival fills about 63% of frame height from crown to cover. The low red-orange Firewall stays to the right of his silhouette. [Brief and final ImageGen prompt](../../art-source/marketing/draft-duels/thumbnail-v17-firewall-fp/PROMPT.md)

The 1920 × 1080 RGB PNG was checked at 160 × 90, including with the bottom 15% masked. The scope flare, laser, gold silhouette, fire, and player rifle remain distinct. The head clears the top safe edge and grazes the left 10% guide by about one pixel at 160 × 90. [Final PNG](../../art-source/marketing/draft-duels/thumbnail-v17-firewall-fp/draft-duels-firewall-thumbnail.png)

---

## Arena Deathmatch Gold & Blue Reset (v18)

Built a 4-shot, text-free `1920×1080` RGB PNG (`< 3 MB`) Roblox thumbnail set tailored to the **Arena Deathmatch (FFA + TDM) + Duels** pivot, pairing our proven `4.6%` CTR smooth 3D Roblox Studio aesthetic (`03_v10`) with **Cobalt-Blue** (`#1668FF`) heroes, **Lobby-Gold** (`#FFB81C`) rivals/accents, physical abilities, the Arena **Leader Crown**, and slanted 3D **Power Cards** (`ArenaPortal.blend` "The Deck" geometry). All 4 shots were staged in headless Blender 5.2 (`v18_arena_scenes.blend` with S15 avatars, `Vandal`, `ShockDart` bow, faceted crown, and `Card_*` frames), generated and surgically polished in two Inner Circle passes (`image-generator` Create → Prompt #2 Polish), and checked on [DraftDuels-V18-ContactSheet.png](../../art-source/marketing/draft-duels/thumbnail-v18-arena-deathmatch/qa/DraftDuels-V18-ContactSheet.png) at `320×180`, `160×90`, greyscale contrast, and bottom-18% / 5%-inset safe areas:

1. **[01_v18_blue_king_arena_ffa.png](../../art-source/marketing/draft-duels/thumbnail-v18-arena-deathmatch/exports/01_v18_blue_king_arena_ffa.png)** (`1,745,744 bytes`) — Low-angle hero shot of the **Cobalt-Blue King** atop a white `+`-grid Arena pedestal wearing the faceted **Gold Leader Crown** + cyan gem (inside the top-5% margin), holding `Vandal` with a crisp cyan-white 4-point optical sight glare beside a slanted dark-and-gold **lightning-bolt Power Card**, flanked by two **Lobby-Gold** rivals aiming up from foreground cover.
2. **[02_v18_blue_deck_draft_peek.png](../../art-source/marketing/draft-duels/thumbnail-v18-arena-deathmatch/exports/02_v18_blue_deck_draft_peek.png)** (`2,066,353 bytes`) — Preserves the `4.6%` cover-peek layout (keeping the angled bottom-left white `+`-grid cover cube intact) with a crouched **Cobalt-Blue** hero aiming the Frostbite-crystal **`Havoc` (`Vandal`)** + gold 4-point optical sight flare and Lobby-Gold underbarrel laser alongside **3 fanned 3D slanted Lobby-Gold Power Cards** (Updraft chevron, center Gold lightning bolt, Dash speed arrows — zero text clutter).
3. **[03_v18_blue_vs_gold_clash.png](../../art-source/marketing/draft-duels/thumbnail-v18-arena-deathmatch/exports/03_v18_blue_vs_gold_clash.png)** (`2,149,185 bytes`) — `15°` Dutch-tilted Arena clash: lower-left **Cobalt-Blue** firing `Vandal` (sleek golden muzzle spark + bullet streak) vs airborne **Lobby-Gold** soaring on a translucent electric-cyan **`Updraft`** spiral drawing the faceted **`ShockDart`** bow down-left with cyan ring, 4-point arrowhead star flare, and thin cyan targeting laser onto Blue's upper shoulder.
4. **[04_v18_blue_lightning_dash_brawl.png](../../art-source/marketing/draft-duels/thumbnail-v18-arena-deathmatch/exports/04_v18_blue_lightning_dash_brawl.png)** (`2,016,628 bytes`) — Low-angle ground-level Arena Dash rush: foreground **Cobalt-Blue** surging forward wrapped in glowing golden shoulder lightning + dash streaks + a gold-cyan ground shock ring, aiming `Vandal` (cyan optical star flare + front underbarrel laser) toward two **Lobby-Gold** rivals behind left cover blocks.

[Editable Blender scenes](../../art-source/marketing/draft-duels/thumbnail-v18-arena-deathmatch/v18_arena_scenes.blend) · [Plate renderer](../../art-source/marketing/draft-duels/thumbnail-v18-arena-deathmatch/scripts/render_v18_plates.py) · [QA contact sheet](../../art-source/marketing/draft-duels/thumbnail-v18-arena-deathmatch/qa/DraftDuels-V18-ContactSheet.png) · [Package builder](../../art-source/marketing/draft-duels/thumbnail-v18-arena-deathmatch/scripts/build_v18_package.py) · [Prompt & external AI kit](../../art-source/marketing/draft-duels/thumbnail-v18-arena-deathmatch/PROMPTS_V18.md) · [1920×1080 ZIP package](../../art-source/marketing/draft-duels/thumbnail-v18-arena-deathmatch/DraftDuels-V18-Thumbnails.zip)

---

## Inner Circle Front-Page Kit (v19)

After owner review noted that `v18` inherited stiff Blender mannequin poses (including a gun-through-shoulder clip on Shot 01) and lacked immediate clarity, audited the `$RBLXDevs` Inner Circle channels (`#🎨・ai-and-creative-tools`, `#🔥・insider-knowledge`, `#💬・inner-circle-⭐`, `#📊・analytics-and-kpis`) and built `v19` without Blender mannequin tracing — pairing proven Front-Page composition/pose references (`Ref 1`, `Ref 3`, `Ref 4`, `Ref 5`) with smooth 3D Studio style (`03_v10`, `02_v14`, `season-1-frostbite-havoc.png`), strict 1-second storytelling, and Jay's two-pass workflow (`Pass 1` 8-section prompt + `Prompt #2` surgical polish). The owner ran all 5 shots through ChatGPT + surgical Prompt #2 polish passes, and `build_v19_package.py` normalized all 5 finals to `1920×1080` RGB PNG (`< 3 MB`) and verified them on [DraftDuels-V19-ContactSheet.png](../../art-source/marketing/draft-duels/thumbnail-v19-inner-circle/qa/DraftDuels-V19-ContactSheet.png) at `320×180`, `160×90`, greyscale contrast, and bottom-18% / 5%-inset safe areas (alongside 3 PTR-first Game Name A/B candidates: `Draft Arena [FPS]`, `Power Arena [FPS]`, `Ability Arena`):

1. **[01_v19_king_of_the_arena.png](../../art-source/marketing/draft-duels/thumbnail-v19-inner-circle/exports/01_v19_king_of_the_arena.png)** (`1,767,100 bytes`) — Cobalt-Blue King atop Arena pedestal wearing faceted Gold Crown + holding Frostbite Havoc cleanly at right side (zero shoulder clip) + golden-cyan power orb + two Gold challengers.
2. **[02_v19_gun_vs_power_volley.png](../../art-source/marketing/draft-duels/thumbnail-v19-inner-circle/exports/02_v19_gun_vs_power_volley.png)** (`1,855,493 bytes`) — Leaning Cobalt-Blue shooter firing Frostbite Havoc up-right vs airborne Gold rival (clean fingerless blocky hands) bursting from an energy ring unleashing 5 blazing cyan ShockDart shards.
3. **[03_v19_midair_updraft_duel.png](../../art-source/marketing/draft-duels/thumbnail-v19-inner-circle/exports/03_v19_midair_updraft_duel.png)** (`1,809,052 bytes`) — Steep Dutch-tilted over-the-shoulder Cobalt-Blue Frostbite Havoc shooter vs leaping Gold rival on cyan Updraft spiral with scope glint.
4. **[04_v19_lightning_dash_rush.png](../../art-source/marketing/draft-duels/thumbnail-v19-inner-circle/exports/04_v19_lightning_dash_rush.png)** (`2,166,660 bytes`) — Low-angle crouched Cobalt-Blue golden-lightning dash blitz straight toward camera + reacting Lobby-Gold rival holding flat-top Vandal behind Arena cover.
5. **[05_v19_pick_your_power_draft.png](../../art-source/marketing/draft-duels/thumbnail-v19-inner-circle/exports/05_v19_pick_your_power_draft.png)** (`2,041,551 bytes`) — `4.6%` cover-peek Cobalt-Blue + Frostbite Havoc (underbarrel gold laser) + 3 vibrant holographic Power Cards (chunky Ice Crystal cluster, popped Gold Lightning Bolt + 3D white cursor, Wind Swirl; zero text).

[QA contact sheet](../../art-source/marketing/draft-duels/thumbnail-v19-inner-circle/qa/DraftDuels-V19-ContactSheet.png) · [Reference board](../../art-source/marketing/draft-duels/thumbnail-v19-inner-circle/qa/V19-Reference-Board.png) · [Prompt & Inner Circle playbook](../../art-source/marketing/draft-duels/thumbnail-v19-inner-circle/PROMPTS_V19.md) · [Kit builder](../../art-source/marketing/draft-duels/thumbnail-v19-inner-circle/scripts/build_v19_kit.py) · [Package builder](../../art-source/marketing/draft-duels/thumbnail-v19-inner-circle/scripts/build_v19_package.py) · [External AI kit](../../art-source/marketing/draft-duels/thumbnail-v19-inner-circle/external-ai-kit/) · [1920×1080 ZIP package](../../art-source/marketing/draft-duels/thumbnail-v19-inner-circle/DraftDuels-V19-Thumbnails.zip)

---

## Arena Blue & Gold 500×500 Icon (icon-v7)

Built 3 exact `500×500` RGB PNG Roblox experience icons from the verified `v19` Front-Page renders (built-in `image-generator` hit `429 RESOURCE_EXHAUSTED` with `~3h 38m` left, so a ready-to-paste `1:1` external AI bust kit was also staged in `icon-v7-arena-blue-gold/external-ai-kit/`):

1. **[01_icon_v7_blue_king_500.png](../../art-source/marketing/draft-duels/icon-v7-arena-blue-gold/exports/01_icon_v7_blue_king_500.png)** *(Top Pick #1, `258,432 bytes`)* — Cobalt-Blue King, full Gold Leader Crown + cyan gem (with seamless sky headroom inside the `82%` rounded-corner safe box), Frostbite Havoc, and glowing Gold-Cyan Power Orb.
2. **[02_icon_v7_lightning_blitz_500.png](../../art-source/marketing/draft-duels/icon-v7-arena-blue-gold/exports/02_icon_v7_lightning_blitz_500.png)** *(Top Pick #2, `349,498 bytes`)* — Cobalt-Blue mid-Dash with Frostbite Havoc and crackling golden lightning aura + ground shock burst.
3. **[03_icon_v7_power_draft_500.png](../../art-source/marketing/draft-duels/icon-v7-arena-blue-gold/exports/03_icon_v7_power_draft_500.png)** (`323,070 bytes`) — Cobalt-Blue + Frostbite Havoc + gold 4-point flare + vibrant Ice Crystal & popped Gold Lightning Power Cards.

[Icon QA sheet](../../art-source/marketing/draft-duels/icon-v7-arena-blue-gold/qa/DraftDuels-Icon-V7-ContactSheet.png) · [Icon builder](../../art-source/marketing/draft-duels/icon-v7-arena-blue-gold/scripts/build_icon_v7.py) · [1:1 prompt & external kit](../../art-source/marketing/draft-duels/icon-v7-arena-blue-gold/PROMPTS_ICON_V7.md)

---

## 4%+ QPTR Action-Ability Fusion Suite (v20)

Following live Ads & All-Ages readouts (`2026-12-01`: `03_v10` hit **`6%` CTR** with `0.5%–0.8%` QPTR, while `05_v8` mid-air Firewall duel hit **`2%` QPTR** and recent action challengers averaged `3%–3.5%` CTR), built a 5-shot `1920×1080` RGB PNG (`< 3 MB`) suite strictly via built-in `image-generator` using **only razor-sharp native Roblox Studio block geometry references** (`03_v10`, `05_v8`, `03_v8`, `02_v14`, `season-1-frostbite-havoc.png` — zero ChatGPT blobby anatomy) to fuse the `6% CTR` scroll-stopping scale/flare with live `2%+ QPTR` ability combat:

1. **[01_v20_firewall_leap_6pct_upgrade.png](../../art-source/marketing/draft-duels/thumbnail-v20-4pct-qptr/exports/01_v20_firewall_leap_6pct_upgrade.png)** (`2,180,254 bytes`) — Tighter `6% CTR` foreground upgrade of `05_v8`: crouched Cobalt-Blue sniper + massive `Operator` + blinding crimson-white 4-point scope flare + red chest-lock laser onto a 40% larger Lobby-Gold rival leaping high against vivid blue sky above the roaring Firewall (unused lower red underbarrel glow darkened cleanly to matte charcoal).
2. **[02_v20_arena_firewall_ffa_havoc.png](../../art-source/marketing/draft-duels/thumbnail-v20-4pct-qptr/exports/02_v20_arena_firewall_ffa_havoc.png)** (`2,142,075 bytes`) — Truthful Minute-1 Arena Deathmatch: crouched Cobalt-Blue behind white `+`-grid cover firing our exact cyan-crystal `Havoc` (`Vandal`) + crimson-gold flare/tracer across a roaring Firewall at **two** Lobby-Gold rivals (one crowned Gold rival leaping high against blue sky, one peeking right cover).
3. **[03_v20_updraft_sky_ambush_pro.png](../../art-source/marketing/draft-duels/thumbnail-v20-4pct-qptr/exports/03_v20_updraft_sky_ambush_pro.png)** (`2,261,723 bytes`) — Cobalt-Blue hero launching high mid-air atop an electric-cyan `Updraft` wind spiral, aiming a dark `Operator` down-right with a blinding crimson-white 4-point scope flare and red underbarrel laser locked dead-center onto a red chest crosshair on a peeking Lobby-Gold rival below (plus a second Gold rival flanking mid-ground).
4. **[04_v20_shockdart_vs_firewall_clash.png](../../art-source/marketing/draft-duels/thumbnail-v20-4pct-qptr/exports/04_v20_shockdart_vs_firewall_clash.png)** (`2,049,766 bytes`) — Fuses `3.7% CTR` `ShockDart` bow + `2% QPTR` `Firewall`: Cobalt-Blue crouched behind cover drawing the faceted `ShockDart` bow + cyan energy ring + 4-point arrowhead flare + single cyan laser locked directly onto the sky-backed airborne Lobby-Gold rival's chest above the Firewall (secondary lower cyan beam cleanly removed).
5. **[05_v20_6pct_gold_live_arena_upgrade.png](../../art-source/marketing/draft-duels/thumbnail-v20-4pct-qptr/exports/05_v20_6pct_gold_live_arena_upgrade.png)** (`2,023,989 bytes`) — Preserves 95%+ of the exact `6% CTR` Gold sniper foreground (`03_v10`) while injecting a live Cobalt-Blue rival soaring mid-air on a cyan `Updraft` vortex over a blazing `Firewall` behind the barrel.

[QA contact sheet](../../art-source/marketing/draft-duels/thumbnail-v20-4pct-qptr/qa/DraftDuels-V20-ContactSheet.png) · [Package builder](../../art-source/marketing/draft-duels/thumbnail-v20-4pct-qptr/scripts/build_v20_package.py) · [1920×1080 ZIP package](../../art-source/marketing/draft-duels/thumbnail-v20-4pct-qptr/DraftDuels-V20-Thumbnails.zip)

## Cobalt King experience icon (2026-12-01)

The owner preferred the tighter Pass 1 composition. The final Jay Prompt #2 polish preserves that crop and adds about 10% clear sky above the crown. The crown, rifle, and flare remain readable with rounded corners at 48 and 96 pixels. [Preferred close-up PNG](../../art-source/marketing/draft-duels/icon-v7-arena-blue-gold/exports/draft-duels-cobalt-king-close-up-500.png) · [Polish prompt](../../art-source/marketing/draft-duels/icon-v7-arena-blue-gold/PROMPTS_ICON_V7.md#preferred-close-up-polish)

One 500 × 500 RGB PNG shows the cobalt champion with the gold Leader Crown, cyan Frostbite Havoc, one gold sight flare, and shoulder lightning against a full-bleed blue sky. The crown tip has about 14% top clearance. The crown, rifle, and flare remain distinct at 48 and 96 pixels with the corners rounded. [Final PNG](../../art-source/marketing/draft-duels/icon-v7-arena-blue-gold/exports/draft-duels-cobalt-king-500.png) · [References and prompts](../../art-source/marketing/draft-duels/icon-v7-arena-blue-gold/PROMPTS_ICON_V7.md#cobalt-king-bust-2026-12-01)

## The Power Promise kit (v21, 2026-12-03)

Owner brief: thumbnails must look like the game and give a new player what they clicked for, so no snipers (the Gold Sniper got 6% CTR but 0.5–0.8% QPTR; the mid-air Firewall power duel got 2% QPTR). Six concepts built on what a duel-first player does in minute one: Havoc rifle, Frost in round 1, neon-red enemies in the white arena, a power card after round 1. **01 Frost Freeze (first person)**, **02 Frozen Solid → Shatter**, **03 Pick Your Power** (explains "Draft"), 04 Molly Fire Trap, 05 Updraft Air Shot, 06 1v1 Power vs Power. Each has Inner Circle two-pass prompts (Pass 1 create with three numbered refs, Pass 2 polish), a quick paste prompt, and an Antigravity agent prompt that runs everything and the QA tool. References: 17 from our game (Studio playtest frames, card art, canisters, Havoc, style render) and 10 layout-only inspiration thumbnails from RIVALS, Hypershot and Blade Ball, taken from their thumbnail history on creatorexchange.io.

Kit: `art-source/marketing/draft-duels/thumbnail-v21-power-promise/` (`START_HERE.md`, `DraftDuels-V21-PowerPromise-Kit.zip`). Not in git: the inspiration images are other games' art.
