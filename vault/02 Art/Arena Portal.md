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

## Source
- `tools/blender/arena_portal/concepts.py` (block-outs, live Blender), `boards.py` (the boards); `concepts/ArenaPortal_Concepts.blend`.
- The spawn pictures lay the render on a real Studio capture; the big pictures use a stand-in room, so the rock and light are not the lobby's.
- The owner's VFX Library plugin isn't in the Studio MCP's plugin list; ask for it to be opened before the effects pass.
