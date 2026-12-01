# Arena portal

The way into the arena: a gate in Lobby V5's Duels hall. Walking in joins. Brief: [Arena Release Build](../01%20Design/Arena%20Release%20Build.md) §8.

**State (2026-11-30): the owner picked The Deck (gold card gate) at place B: the two middle 1v1 bays (Bay_04, Bay_05) and the gantry line at x 0 go, six bays stay.** "The one with the cards is the best ... if we can integrate it well and have really good visual effects, it fits the theme."

## The place
- The hub spawn (0, 1, -1600) looks straight through the Duels gateway (34 x 18) and the tunnel (to z -1660) on to the deck (z -1660 to -1696, y -1). Past it: the chasm, the gantry columns every 26 studs and eight bays.
- From the spawn the gateway is about 280 of 1920 pixels wide. At 100 studs a 22-wide gate shows 140 pixels; over the chasm (z -1707) a 44-wide, 30-high gate fills the gateway.
- The hall is warm brown and dark. Cyan, teal, purple and the gold pads are taken by Locker, Range, Pass and the team edges.

## Where it can stand
| | Size | What it costs |
|---|---|---|
| **A. All 8 bays stay** | about 0.6 (28 wide), on the deck at z -1674, walk round it to the bays | little depth behind the front (about 14 studs); hides the 1v1 signs from the tunnel |
| **B. The two middle 1v1 bays go** (picked) | full size, over the chasm between the gantry lines at x ±26; the column at x 0 goes | six bays stay; the runway beams need a longer span |
| **C. All bays go** | full size with clear rock on both sides | duels only through the PLAY menu |

## Concepts (block-outs, `art-source/lobby/ArenaPortal/concepts/`)
Phone figures are estimates until measured in step 2.

1. **The Deck** (gold, **picked**). The Draft Duels slanted card as a gate: nested card frames going 40 studs back like a riffled deck, big cards fanned at the sides.
   - Surface: real depth (nine frames), light running down the stack, thin streaks. Idle: a ripple runs through the frames. Near: the frames line up straight and the fan opens. Walk in: the frames riffle past and the last one is the loading cover.
   - State: vote = three cards come forward with the map pictures; load = the stack closes flat; people = lit frames.
   - Phone: about 9 frames + 4 cards, about 13 moving parts, 8 to 10k tris. Cheap.
2. **The Breach** (daylight blue). A steel-framed concrete wall blown open, the pieces hanging in the air, and through the hole the map being played now.
   - Surface: the live map's picture on two or three layers that slide against each other as you move (real parallax), sky light, dust and small chips. Idle: the pieces drift and turn slowly. Near: they pull outward and the hole opens. Walk in: the pieces rush past your screen's edges and the picture fills it, which is the loading cover for that map.
   - State: vote = the pieces close in and the candidate maps flick through; load = the hole seals; people = frame lamps.
   - Phone: about 28 moving pieces (BulkMoveTo, half of them at low quality), 2 or 3 large pictures, 6 to 8k tris. The middle one: overdraw up close is the thing to watch.
3. **The Shaft** (the Duels red-orange). A 12-sided bored tunnel with an iris of angled blades, its rings twisting away 45 studs.
   - Surface: rings step-turn against each other with light running down the twist. Idle: the blades breathe. Near: the iris opens. Walk in: the rings rush past and the iris shuts behind you.
   - State: 12 segment lamps = people or the clock; vote = iris half shut; load = shut.
   - Phone: 11 rings + 12 blades moving, about 10k tris. Cheap. Risk: closest to a portal seen before, and the owner turned down a vault door once.

## Built (2026-12-01): The Deck
`Workspace.LobbyV5.Shell.Duels.ArenaGate` (268 parts), placed by `tools/studio/lobby_v5/BuildArenaGate.luau` (sent with `upload_build.py`, kit in `ServerStorage.V5Kit.ArenaPortalKit`). Front face at z -1704, opening 16.5 x 21.5 leaning 12 degrees.

- **Out of the way:** Bay_04_1v1, Bay_05_1v1, gantry Line_0 and the middle bollard are in `ServerStorage.V5Retired` with their tags off. Six bays stay.
- **Model** (`tools/blender/arena_portal/gate.py`, live Blender): each piece is shells united (manifold solver), cut, then a one-segment bevel, split by material. Every piece 1 shell, 0 non-manifold edges. Triangles: Gate 3,988, Leaf 774 (x8, no bevel), Card 2,384 (x5), Mini 540 (x5), feet and brace 1,228: 26.7k in all.
- **Parts:** platform, road, kerbs, rails and colliders, two girders into the rock, knee braces on the longer runway span, chevrons from the tunnel, an ARENA sign and a two-line status plate hung like the bays' signs.
- **Walk-in part:** `Door`, tagged `ArenaPortal`, 4.6 to 7 studs inside the gate; a wall behind it keeps anybody from falling.

**`LobbyClient/Controllers/ArenaPortalFx`:**

| | What happens |
|---|---|
| Idle | a riffle runs down eight card frames (roll, sway, a pulse of light), five outlines are drawn in, three drifting sheets at three depths (beams), cards drawn in from the room, the fan breathes, loose cards turn over to another power |
| Near (46 to 15 studs) | the stack squares up and comes closer, the riffle and the floor arrows quicken, the fan opens, loose cards make way and face you, the hum comes up |
| Live, or nobody in yet | open down to the live map's slanted picture; plate "12 PLAYING" / mode in turn, map and clock ("OPEN NOW" when empty) |
| Vote | the end card comes half way up, the maps flip by, the light runs outward; plate "MAP VOTE", "JOIN NEXT 0:09" |
| Load (people in) | the end card stands close behind the mouth; plate "STARTING" |
| Arena off | the end card shuts the mouth |
| Walk in | from 3 studs before the gate, only moving in: six card frames riffle past the screen edges and the last covers it at 0.44 s, over the loading cover, then off it in 0.18 s. No camera move. Refused: lifts after 1.7 s. During a vote the gate answers but the screen stays yours |

- **Low** (Optimized VFX, or graphics 1 to 3): 30 Hz, three outlines, three loose cards, two sheets, the outer fan cards hidden, half the particles. **Reduced motion:** nothing moves, the walk-in is a 0.2 s fade. Studio switches on Workspace: `PortalLow`, `PortalStill`.
- **Sound:** AmbHum (real recording), the draft's own CardIn cue five times climbing, then Open. No whoosh of its own.
- **Server:** nothing added; the join is `ArenaDoorService` (release session). No remotes here.

**Measured** (Studio on the owner's PC, from 30 studs): +64 draw calls and +28.6k triangles in full, +48 and +21.6k in low; whole frame 4.17 ms with and without it. about 73 CFrames a frame in one BulkMoveTo (fewer in low). **Not measured on a phone.**

**Tested:** live, vote and load faked by attributes; empty arena real; two real walk-ins through to the arena (cards 0.45 s, then zone, then cover); stream-out and back; low; reduced motion; no console errors. **Not tested:** a real phone, two clients, a refused join (arena full), a real map vote.

Captures (`Arena Portal/`): ![spawn](Arena%20Portal/01_spawn.jpg) ![deck](Arena%20Portal/02_deck.jpg) ![close](Arena%20Portal/03_close.jpg) ![side](Arena%20Portal/04_side.jpg) ![vote](Arena%20Portal/05_vote.jpg) ![shut](Arena%20Portal/06_shut.jpg) ![low and still](Arena%20Portal/07_low_still.jpg)
(02 has the fan before its last fit; 05 and 06 are the pass before.)

**Hub signs (owner 2026-12-01):** the gateway sign reads ARENA with DUELS · 1V1 · 2V2 · 3V3 under it (still red-orange, like its gateway); both hub wall screens read ARENA.

**Open:** the loading cover says LOADING DUEL for the arena too; the hall is dark next to the hub.

## Source
- `tools/blender/arena_portal/gate.py` → `art-source/lobby/ArenaPortal/ArenaPortal.blend`, `art-source/lobby/Exports/ArenaPortal.fbx` (asset 95851763974683). Textures `tools/vfx/make_portal_vfx.py` → `art-source/vfx/portal/`, ids in `Config/VfxTextures` (PORTAL_*).
- The FBX import turns the model half round: the build script's frame `Gf` puts it back (x = world -x, z = into the chasm).
- Exact booleans dropped parts of the gate without an error; the MANIFOLD solver didn't. Check shells and non-manifold edges after every union.
- Concept block-outs: `tools/blender/arena_portal/concepts.py`, `boards.py`; `concepts/ArenaPortal_Concepts.blend`. The spawn pictures lay the render on a real Studio capture.
- The owner's VFX Library plugin isn't in the Studio MCP's plugin list, so its textures were not looked at.
