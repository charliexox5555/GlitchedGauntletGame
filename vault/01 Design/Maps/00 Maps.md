# Maps

The match maps: a mix of RIVALS (fast, simple, run-and-gun readable) and Valorant (disciplined layouts, callouts, clean value structure). The rules for building one are in the [Game Plan](../../05%20Production/Game%20Plan.md) §5.

**Redesign 2026-11-16:** every map is redesigned from the RIVALS map study in the **RIVALS-clean** look (owner). The **release lineup is 8 regular maps (1v1/2v2) + 5 large maps (3v3, also for 2v2)**: Arena, Rooftops, Pier, Courtyard, Bunker, Foundry, Snowpeak, Model Kit; Big Arena, Dockyard, Old Town, Metro, Greenhouse. Table, build order and open questions: [Map Lineup Brainstorm](Map%20Lineup%20Brainstorm%202026-11-16.md) → Release lineup. The roster below is the old one, kept until the new maps replace it. **Overnight 2026-11-16: all 13 built in the match place** (new ids Rooftops3, Bunker3, Snowpeak3, OldTown3, Metro3, Greenhouse3; Courtyard, Foundry, ModelKit): status and grades in [Overnight Run](Overnight%20Run%202026-11-16.md).

**Test one map (2026-11-21):** in Studio, type the map into the **Workspace attribute `LockMap`** (its id like `Snowpeak4` or its vote name like `Snowpeak`, any case). Every match then plays that map and the map vote is skipped; clear it to vote again. Studio only, so a value left in the saved place never pins live servers. A name that matches no installed map warns in Output and the vote runs as usual (`MatchService.pickMap`).

**Next maps (owner, 2026-11-21):** Rooftops, Greenhouse, Foundry, Canyon Outpost (regular) and Castle (large, 3v3 only), Rooftops first: [Map Lineup 2026-11-21](Map%20Lineup%202026-11-21.md).

**Rooftops out of the pool (owner, 2026-11-29, for now):** no vote or random pick offers it; the model stays in `ServerStorage.Maps` and `Config/Match MAPS` says how to bring it back. Beginner 2v2 always plays Arena.

**Rotation (owner, 2026-11-20; Rooftops4, Greenhouse4, Foundry4 and CanyonOutpost added 2026-11-21):** only **Arena, Pier, Wharf, Snowpeak4 (shown as SNOWPEAK), Rooftops4 (shown as ROOFTOPS), Greenhouse4 (shown as GREENHOUSE), Foundry4 (shown as FOUNDRY), CanyonOutpost (shown as CANYON)** (1v1-2v2) and **Big Arena, Dockyard, Metro4 (shown as METRO), OldTown4 (shown as OLD TOWN)** (2v2-3v3) play (`Config/Match` MAPS, default map Arena). Pulled from rotation and the vote, models kept in the place (ForceMap still loads them): Rooftops3, Courtyard, Bunker3, Foundry, Snowpeak3, ModelKit, OldTown3, Metro3, Greenhouse3 (owner: curved shapes, plain ground, no world round them, not RIVALS/Valorant-like), plus the old Whitebox, BigWhitebox, Rooftops, Bunker, Metro, OldTown, Greenhouse, Snowpeak and Dockyard2. New: **[Wharf](Wharf.md)**, a regular map with RIVALS Docks' flow, built 2026-11-20. Pier and Dockyard containers fixed the same day ([Pier and Dockyard](Pier%20and%20Dockyard.md) → Container fix).

**Release audit and legacy cleanup (2026-11-21):** all 12 release maps audited (0 / 0 / 0 z-fight / float / slope); the 24 legacy map models above, 22 old MapKit libraries and the MapBackups folder were **deleted from the match place** (v1022; v1018 in the version history still has them). Sounds and effects on 9 maps (`tools/studio/maps/ReleaseFx.luau`). Table, deletions and what is left for the owner: [Release Map Audit](Release%20Map%20Audit%202026-11-21.md).

## Release roster (redesign, 2026-11-16)
Owner calls: **no 4v4 at release** (large maps `minTeam 2, maxTeam 3`), keep the name **Arena**, accents and landmarks as below, **no spawn nooks** on any new map ([Spawn Hold](../Spawn%20Hold.md): ghost hold at open-floor markers). Arena and Big Arena are **plain Roblox Parts like RIVALS'** (owner: "keep it simple like rivals for this one"); the themed maps get a Blender kit.

| Map | Size / modes | Learns from (RIVALS) | Identity | Accent | Landmark | Status |
|---|---|---|---|---|---|---|
| [Arena](Arena.md) | regular, 1v1-2v2 | Arena | Grey panel court under open sky, mostly full cover | none (two greys + grid) | the Beacon pylon | 🟡 v2 built (ForceMap), waits on owner |
| [Big Arena](Arena.md) | large, 2v2-3v3 | Big Arena | Arena on a 12-sided court, three lanes, a +14 tower a side | none | the Beacon | 🟡 v2 built (ForceMap), waits on owner |
| [Pier](Pier%20and%20Dockyard.md) | regular | Docks | Duel slice of the container port | red containers | gantry crane | 🟡 layout + kit test, waits on owner |
| [Dockyard](Pier%20and%20Dockyard.md) | large | Docks | Full port, late afternoon | red containers | gantry crane | 🟡 layout + kit test, waits on owner |
| [Wharf](Wharf.md) | regular, 1v1-2v2 | Docks (flow measured) | Morning container wharf, three lanes, two staggered sheds, harbour offices with +12 decks | port colours; A blue / B green buildings | yellow quay crane off the east berth | 🟡 built + checked 2026-11-20, in rotation, waits on owner |
| [Metro4](Metro4.md) | large, 2v2-3v3 | Big Station (flow measured) | Glazed station hall in a city: tracks across the middle with parked trains as the divider, footbridge +14, ticket halls with +10 decks | muted, A blue / B green trims | the glazed faceted train shed | 🟡 v4 built + checked 2026-11-21, in rotation, waits on owner |
| [OldTown4](OldTown4.md) | large, 2v2-3v3 | (own layout, RIVALS-clean lanes) | Collina: a Tuscan hill town at golden hour, +7 hill piazza round a clock tower, loggia with a +12 terrace, house bridges over the flank alleys | cream / ochre / rose stucco, terracotta; A green / B blue shutters and awnings | the brick clock tower with its belfry | 🟡 built + checked 2026-11-21, in rotation, waits on owner |
| [Snowpeak4](Snowpeak4.md) | regular, 1v1-2v2 | Village (flow measured) | Snowpeak2's ski saddle with an open middle: frozen pond + rock, lodge and gondola station per half (+10 decks), snowcats flanking the pond | timber, gondola red, A gold / B blue end paint | the gondola cables climbing off the map | 🟡 built + checked 2026-11-21, in rotation, waits on owner |
| [Rooftops4](Rooftops4.md) | regular, 1v1-2v2 | Construction (flow measured) | A city block at blue hour: team roofs with a front row of roof plant over two alleys (the fall), three colour-lit crossings (plank, catwalk, fire-escape bridge), a sunken games court (-6) round the pump house, +8 billboard and fire-escape decks | brick, sand render, A red / amber star, B purple / pink bolt | the wooden water tank on its steel stand | 🟡 built + checked 2026-11-21, in rotation, waits on owner |
| [Greenhouse4](Greenhouse4.md) | regular, 1v1-2v2 | Studio / Museum (one hall, a raised gallery) | A Victorian palm house in a walled garden: a lily pond with a palm island, planting beds, rockeries in the grand doors, iron galleries at +10 (4 stairs); outside a gravel parterre, the potting house (spawn baffle), a Fern House lane on one flank, a boiler house, yew alcove and +4 rock garden on the other | white iron, glass, terracotta tiles, red brick; A coral flowers / red awnings, B violet / plum | the octagonal glass lantern over the palm; the boiler chimneys | 🟡 built + checked 2026-11-21, in rotation, waits on owner |
| [Foundry4](Foundry4.md) | regular, 1v1-2v2 | Museum (build language, written study), Factory (layout only) | A steel works at night: a melt shop with a glowing molten runner down the middle (a kill zone, two plate bridges, a skimmer gate), the blast furnace closing the west end, the ladle on its car by the pour pit, +12 catwalks joined by a walkway under the overhead crane; yards with stoves, coils, slabs, a shunting loco, a pump house (spawn baffle) | blue-grey steel, corrugated cladding, safety yellow, molten orange; A red-orange / B blue | the blast furnace; the molten runner | 🟡 built + checked 2026-11-21, in rotation, waits on owner |
| [CanyonOutpost](CanyonOutpost.md) | regular, 1v1-2v2 | Westown (written study: mesas, timber variants, tunnel and water tower), Museum (build language) | A sun-baked mining outpost in a red box canyon: an ore track from the mine portal in the west cliff to the tipple (+10) in the east, three ore carts, the water tower straddling the track; each half a barn-red trading post with a false front and porch, an assay hut, a powder shed, a loading dock (+10) with a jib crane over a freight wagon, a rock shelf (+7), the stores shed (spawn baffle) | red rock strata, sand, timber browns, barn red + cream trims; A red-orange / B blue doors | the water tower over the track; the tipple | 🟡 built + checked 2026-11-21, in rotation, waits on owner |
| Courtyard | regular | Village / Westown | Small stone plaza, arcades | terracotta | clock tower | – |
| Old Town | large | Westown | Full plaza and streets, one long marked line | terracotta | clock tower | – |
| Bunker | regular | Backrooms / Gate | Concrete corridors round a light shaft | white light | light shaft | – |
| Foundry | regular | Factory + Onyx | Steel works, molten kill channel, catwalks | molten orange | ladle / furnace | – |
| Metro | large | Station | Two platforms, parked trains | yellow line | station clock | – |
| Snowpeak | regular | Village / Iceberg | Ski lodge and yard | red lodge trim | gondola | – |
| Greenhouse | large | Museum interiors | Glass halls, dome, bridge | green glass | dome | – |
| Model Kit | regular | Chess / Playground | Giant-scale hobby workbench | cutting-mat green | glue pot | – |

**Retired when the new ones are approved:** Whitebox → Arena; Big Whitebox → Big Arena; Dockyard / Dockyard2 → Dockyard + Pier; Rooftops / Rooftops2 → Rooftops; Old Town / OldTown2 → Old Town + Courtyard; Bunker / Bunker2 → Bunker; Metro / Metro2 → Metro; Greenhouse / Greenhouse2 → Greenhouse; Snowpeak / Snowpeak2 → Snowpeak. The roster below is the old one.

**Every map rebuild follows the [Map Quality Standard](Map%20Quality%20Standard.md)** (2026-11-06): pipeline, hard rules, audits, review loop and the `<Map>2` convention.

**Status (2026-11-03):** the **release lineup is 8 maps** (decided by Claude overnight on the user's "use your judgement"; research below). **Built in Studio:** Whitebox, Big Whitebox, Dockyard, Metro, Old Town (all playable as matches; `Workspace.ForceMap` = map id in Studio to test one). **Concepts:** Rooftops, Bunker. Matches pick a map by team size from `Config/Match MAPS`.

## Release lineup (2026-11-03)
Why 8: Valorant launched with 4 maps, its TDM and Skirmish modes with 3 each; RIVALS (about 30 maps now) holds a vote before each duel and forces its "Big" maps at 3v3 and up, reusing one layout family at two sizes. So: enough variety for a vote at every team size, small maps for duels, big ones for 3v3–4v4, indoor and outdoor, and one cheap "Big" twin of the first map.

| Size | Map | Teams | Where | Theme |
|---|---|---|---|---|
| Small | Whitebox | 1v1–2v2 | outdoor (sky) | white panel arena |
| Small | Rooftops | 1v1–2v2 | outdoor | concept |
| Medium | Bunker | 1v1–3v3 | indoor | concept |
| Medium–large | Dockyard | 1v1–4v4 | outdoor, dusk | container port |
| Large | Metro | 2v2–4v4 | indoor | metro station |
| Large | Old Town | 2v2–4v4 | outdoor, afternoon | stone plaza |
| Large | Big Whitebox | 3v3–4v4 | outdoor (sky) | Whitebox, bigger |
| Medium–large | Greenhouse | 2v2–4v4 | glass halls + garden | botanical conservatory (chosen by the user 2026-11-03) |
| Medium | Snowpeak Lodge | 1v1–3v3 | snow, lodge interior | ski lodge and cable-car station (chosen by the user 2026-11-03) |

**9 maps** after the user's 2026-11-03 review: Rooftops and Bunker confirmed, Greenhouse and Snowpeak Lodge picked from four candidates (Greenhouse, Snowpeak Lodge, Museum, Canyon Outpost; the last two stay as ideas).

## Roster
| Map | Status | Modes | Idea | Built with |
|---|---|---|---|---|
| [Whitebox](Whitebox.md) | 🟡 Built, layout approved | 1v1, 2v2 | White panels under a big sky; four pillars around a diamond | Parts in Studio |
| [Big Whitebox](Big%20Whitebox.md) | 🟡 Built in Studio 2026-11-03, playtested solo | 3v3–4v4 | Whitebox scaled up: 120 × 176 room, three lanes, two perches a side. Origin (0, 200, -1500) | Parts (MapKit script) |
| [Dockyard](Dockyard.md) | 🟡 Built in Studio 2026-11-03, playtested solo (lighting brightened) | 1v1 to 4v4 | A container pier at dusk: red / blue / green lanes, a gantry crane over the middle, a Shed on each flank, harbour on both sides. Origin (-1500, 200, 0) | Blender kit (`Kit`) plus Parts |
| [Metro](Metro.md) | 🟡 Built in Studio 2026-11-03, playtested solo | 2v2–4v4 | Meridian station: two platforms, a sunken track lane with two staggered trains, a terrace over each end, service-corridor flanks. Origin (1500, 200, 0) | Blender kit (`Station`) plus Parts |
| [Old Town](Old%20Town.md) | 🟡 Built in Studio 2026-11-03, playtested solo | 2v2–4v4 (large) | Sunlit stone plaza, fountain, arcades with a cafe terrace, shaded alleys, a clock tower; origin (0, 200, 1500) | Blender kits (`Structure`, `Props`) plus Parts |
| [Greenhouse](Greenhouse.md) | ✅ Installed in Studio 2026-11-03 (audit 0) | 2v2–4v4 | A Victorian conservatory: a glass dome over a fountain with a gallery and bridge, Fern Houses, glass Wings, brick Sheds (left) and an outdoor Terrace (right). Origin (1500, 200, -1500) | Blender kits (`Structure`, `Garden`) plus Parts |
| [Greenhouse2](Greenhouse2.md) | 🟡 Round 1 built overnight 2026-11-06 (ForceMap only, awaiting approval) | 2v2–4v4 | Greenhouse rebuilt to the Map Quality Standard on the kept layout. Origin (0, 200, 3000) | Blender kits (`Structure`, `Garden`) plus Parts |
| [Rooftops](Rooftops.md) | ✅ Installed in Studio 2026-11-03 (audit 0) | 1v1, 2v2 | A city block at blue hour: two team roofs over a sunken Pit with a water-tank tower, side towers (+8) on a gangway and a plank ramp, 8-wide alleys to fall into (KillDepth 24). Origin (1500, 200, 1500) | Blender kit (`Kit`, asset 112960022711405) plus Parts |
| [Bunker](Bunker.md) | ✅ Installed in Studio 2026-11-03 (audit 0) | 1v1–3v3 | The Sunwell Bunker's lower levels: a 40 × 40 sunwell under a 64-stud light shaft with a sun plinth, a ring catwalk at +12, overlooks, galleries behind jammed blast doors, lockers / control / pump rooms on tight flanks. Origin (-1500, 200, 1500) | Parts greybox plus a Blender kit (`Bunker`) in the Lobby's style |
| [Snowpeak Lodge](Snowpeak%20Lodge.md) | ✅ Installed in Studio 2026-11-03 (audit 0) | 1v1–3v3 | A two-storey timber ski lodge in the middle of a snowy saddle, a gondola station on each flank with its cable climbing off the map, a frozen pond. Origin (-1500, 200, -1500) | Blender kit plus Parts |

## What every map shares
- **No z-fighting (user, 2026-11-03):** no two visible surfaces may share a plane and overlap (the renderer flickers between them). Parts butt edge to edge instead of overlapping; trims, paint, bands, caps, signs and cloth stand **≥ 0.05 studs proud** of the surface they sit on; split-material parts in a kit piece meet without coincident faces. Checked in Studio by `tools/studio/maps/Audit.luau` (`loadstring(src)("<Map>")`: rays at shared planes, hidden faces skipped; full list to `art-source/maps/<Map>/audit.json`). MeshParts are tested against their real triangles (EditableMesh, front faces only), not their Box collision, so a kit piece's bounding box no longer causes false pairs. **Target 0.** At 0 on 2026-11-03: Whitebox, Big Whitebox, Dockyard, Metro, Old Town, Bunker, Greenhouse, Rooftops, Snowpeak.
- **Mesh size cap:** no kit piece over **2048 studs** on any axis. Roblox shrinks a bigger mesh to fit on upload, and the piece then lands out of place (Snowpeak's 3000-stud mountain range floated as shards until it was cropped to 2000).
- **Looks natural:** props sit believably (no floating piles, nothing clipping), windows follow floor heights on a regular rhythm, door and window frames match their openings.
- **Rules:** Game Plan §5: three lanes, half cover 3 / full cover 7+, doors at least 6 wide, two exits per room, spawns out of sight.
- **Check before building:** a layout script like `tools/maps/whitebox_layout.py` that prints gaps, sightlines and route times.
- **Stages:** greybox → play → look, with a review at each stop.
- **Tracking:** the [Asset Tracker](../../06%20Assets/Asset%20Tracker.md) row and a note in `05 Production/Playtests/` for each test.

## How a map is built (pipeline, 2026-11-03)
The Lobby's proven hybrid ([Lobby Kit](../../02%20Art/Lobby%20Kit.md) → Pipeline), adapted for match maps: **Parts are the gameplay and the collision; a Blender kit is the look.**
1. **Concept + layout check:** `tools/maps/<map>_layout.py` (like `whitebox_layout.py`): the top-down plan as data, printing gaps, sightlines, spawn safety, cover spread and route times, and writing `vault/02 Art/References/maps/<map>/<map>-layout.svg`. Rules: Game Plan §5 and "What every map shares" above.
2. **Greybox:** `tools/studio/maps/<Map>/Greybox.luau`, on the shared prelude `tools/studio/maps/MapKit.luau` (`newMap`, `section`, `box`, `wedge`, `cyl`, `spawnPad`, `barrier`, `report`). Bundle with `python tools/studio/maps/bundle.py <Map> Greybox -o <file>` and run it in the match place (edit mode). It builds `Workspace.<Map>` (Greybox / Art / Spawns / Barriers) at the map's own world origin, 4 spawns per team tagged `ArenaSpawn_A` / `ArenaSpawn_B`, barriers tagged `ArenaBarrier`.
3. **Blender kit:** `tools/blender/build_map_kit_<map>.py` (on `lobbykit.py` helpers) → `art-source/maps/<Map>/Kit_<Map>.blend`, one `Map_<Piece>` collection per piece at the origin, plus a contact sheet render in `vault/02 Art/References/maps/<map>/`. Export: `blender --background --factory-startup art-source/maps/<Map>/Kit_<Map>.blend --python tools/blender/export_lobby_kit.py -- --maps <Map> <Group>` → `art-source/maps/<Map>/Exports/`. Upload: `python tools/opencloud/upload_models.py --maps <Map> --group 11116787 <Group>`.
4. **Install + dress:** `python tools/studio/maps/kit_bundle.py <Map> <Group> -o kit.luau` (run in the match place: `ServerStorage.MapKit.<Map>`), then `tools/studio/maps/<Map>/Art.luau` places pieces with `put()` and hides replaced greybox with `hide()` (the greybox stays the collision), and `Lighting.luau` for the map's look.
5. **Check:** walk it, screenshots from each spawn, the middle and an overview, the mobile budget, then save the place and back up `art-source/maps/<Map>/<Map>.rbxm`.

**World origins** (so maps in Workspace never overlap): Whitebox (0, 200, 0); each new map gets its own origin, listed in its note.
