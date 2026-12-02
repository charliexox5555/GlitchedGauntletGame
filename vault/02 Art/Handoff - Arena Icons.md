# Handoff to ChatGPT: the arena's icons and pictures (2026-11-30)

For ChatGPT (image generation). The owner: "improve all the icons, like the leave icon I don't really like, the crown icon, the death icon ... a more satisfying and game-like look". Several of today's icons are not pictures at all: the crown and the leave sign are drawn with UI rectangles. This asks for **one matching set** to replace them, plus the kill medals the arena has slots for.

**Game:** Draft Duels, an original Roblox shooter. The arena is a free-for-all deathmatch: most kills wins, you pick a power card when you respawn, the leader wears a crown.

**You make pictures only.** Save the PNGs below in this folder. Don't edit code, upload, publish, or stage with `git add -A`. Claude checks each file, uploads it and puts its id in `src/shared/Config/ArenaIcons.luau`.

## The look (every picture)
- **Chunky, faceted game icons**: thick simple shapes, flat angled planes, a bright bevel on the top-left edges, a deeper shade on the lower-right, a thick dark base like a cut metal badge. Think "a solid, heavy collectible", not clip art.
- **Readable at 28 px**: one bold silhouette, two or three tones, no thin lines, no small details, no texture noise.
- **Corners are cut or angled**, not round. No circles as a frame, no pill shapes.
- **No glow halos, no neon edges, no drop shadow, no outline stroke, no text or numbers** (except the numbers on the three place badges), no background.
- Colours: gold `#FFC83D` (deep gold `#B9811A`, highlight `#FFF0B8`), coral `#FF6B57`, cyan `#3FE0F2`, white `#F4F6F9`, charcoal `#262629`, silver `#C9D2DE`, bronze `#D9935A`, magenta `#E0249F`.
- Original. Nothing from Valorant, RIVALS, Fortnite, Call of Duty or any other game: no copied skull, crown or medal.
- Same camera (straight on, a hair from above), same light (top left), same bevel width in all of them, so they read as one set.

## Files
Folder: `art-source/ui/arena-icons/`. All **1024 x 1024 PNG, real transparency, centred, 8% empty margin** unless the table says otherwise. Test each on charcoal `#262629`, on white, and on a bright sky blue before saving.

| File | What | Drawn at | Notes |
|---|---|---|---|
| `Crown.png` | The leader's crown | 26 px (top bar), 40 px (leaderboard), over a head in the world, 70 px (winner) | Gold, **three** chunky angled points, the middle one tallest, a thick band with one inset cut diamond (coral). Wider than tall (about 1.3 : 1) |
| `Leave.png` | Leave the arena | 26-30 px on a dark round button | Solid **white** only, no colour (it sits on a dark button): an open doorway slab with a fat arrow going out to the right |
| `Skull.png` | Somebody is down | 18-40 px | White with grey planes: a chunky angular skull, big square eye sockets, no teeth detail, friendly-game not gory |
| `Headshot.png` | Headshot in the kill feed | 24 px | The same skull, gold, with a hole punched by a small angular crack in the forehead |
| `KillEmblem.png` | The emblem in the kill pop under the crosshair | 34-46 px | **Solid white silhouette only** (the game tints and splits it): two crossed angular blades behind a small skull, very simple |
| `PowerReady.png` | A power is waiting for your next respawn | 22 px | Gold: a power card tilted, with a bold upward chevron cut out of it |
| `Eliminated.png` | You were eliminated (no killer to name) | 44 px | Coral: a cracked shield, split in two angled halves |
| `Double.png` | Two kills close together | 128 px, for a second | Medal: two stacked chevrons over a charcoal hex-cut plate, **white and cyan** |
| `Triple.png` | Three | 128 px | Same plate, three chevrons, **gold** |
| `Quad.png` | Four | 128 px | Same plate, four chevrons and two short side wings, **gold and coral** |
| `Rampage.png` | Five or more | 128 px | The biggest of the set: the skull on the plate, big angled wings, coral and gold, spikes at the top |
| `LeaderDown.png` | You took down the leader | 128 px | The crown split in two by an angled slash, gold pieces, coral slash |
| `Streak.png` | 5, 10, 15 kills in one life | 128 px | The plate with a faceted flame: coral outside, gold inside, white core |
| `Place1.png` | First place | 74 px | Gold cut-corner badge, a bold **1** |
| `Place2.png` | Second | 58 px | Same badge, silver, **2** |
| `Place3.png` | Third | 58 px | Same badge, bronze, **3** |
| `WinnerRays.png` | Behind the winner's name | 1100 x 420 px | **2048 x 782 PNG.** Wide angled gold light blades spreading left and right from the middle, hard edges, fading to fully transparent at the ends and the top; a quiet centre, because the name sits on it. Max 55% opacity |
| `Settings.png` | The settings button beside Leave | 26 px | White only, matching `Leave.png`: a chunky gear with six square teeth |
| `Scoreboard.png` | The touch button that opens the leaderboard | 28 px | White only: three fat bars, the middle one tallest, with the crown's silhouette over it |
| `Health.png` | Beside the health number | 26 px | White only: a fat plus with cut corners |
| `Shield.png` | Beside the shield number | 24 px | Cyan `#3FE0F2` with a lighter top plane: a chunky angular shield |
| `Stopwatch.png` | Beside the match clock | 22 px | White only: an octagonal stopwatch, one bold hand |

## Prompt to start from
> A set of premium game UI icons for an original Roblox shooter called Draft Duels. Subject: **[what the table says]**. Style: chunky low-poly faceted emblem, thick simple silhouette that reads at 28 pixels, flat angled planes, crisp bright bevel on the top-left edges, darker lower-right planes, a heavy cut-metal feel, cut corners instead of rounded ones. Straight-on view a hair from above, hard key light from the top left. Colours: **[from the table]**. Transparent background, isolated, centred, 8% empty margin. No text, no outline stroke, no glow, no drop shadow, no frame, no background, no texture noise, no small details. Must look like one piece of a matching set.

Make `Crown.png` first, show it at 1024 px and at 28 px on charcoal, and get the owner's yes before the rest: every other icon copies its bevel, light and weight.

## Check before handing back
1. All files there, with these exact names, real alpha (no baked checkerboard), nothing touching the edge.
2. One contact sheet `art-source/ui/arena-icons/Preview.png`: every icon at 128 px, 48 px and 28 px on charcoal, white and `#8FC6EE`.
3. The white-only ones (`Leave`, `KillEmblem`, `Settings`, `Scoreboard`, `Health`, `Stopwatch`) are pure white plus alpha.
4. Crown, medals and place badges share the same bevel and gold.

## Where they go (for Claude)
- `Config/ArenaIcons.luau` keys: Crown, Leave, PowerReady, Eliminated, Double, Triple, Quad, Rampage, LeaderDown, Streak, Place1-3, WinnerRays. Empty ids draw the old shapes, so they can go in one by one. `Util/ArenaArt` puts them on; no Studio edit needed.
- Skull and Headshot: `Theme.ICON.Skull` (top bar, leaderboard `Row.Body.NameLine.Dead`) and `UI.Templates.KillFeed.Row.Strip.Head`. They change duels too: ask the owner first.
- KillEmblem: `UI.Match.KillFeed.Canvas.KillPop.Group.Disc` Emblem / SplitA / SplitB (duels too).
- Settings, Scoreboard, Health, Shield, Stopwatch: `MatchSettingsTopbar`, `Touch.Root.TopLeft`, `BottomHud`, `TopBar` / `ArenaTopBar` (duels too).

## Roblox integration (2026-11-30)

All 22 approved PNGs are uploaded under the Draft Duels group `11116787`. The [upload ledger](../../art-source/uploads.json) records each Decal and its image ID. [ArenaIcons](../../src/shared/Config/ArenaIcons.luau) uses the image IDs, and `ArenaArt` preloads the set when the client joins Arena. The [contact sheet](../../art-source/ui/arena-icons/Preview.png) shows the full set at 128, 48 and 28 px.

The Arena client binds the art at runtime. The crown scales to fill its existing holders. The scoreboard and top-bar player cards display the skull when someone is down. Shared kill feed, combat HUD, touch scoreboard and toolbar art are selected for Arena by match ID. The Arena Leave and Settings buttons and the touch scoreboard use the shared click and shake feedback alongside their existing press scale.

Verified in local Studio Play Solo in place `71551303511506`. All 22 images reported a successful preload. Desktop checks covered the HUD, a headshot feed row, the kill pop and its split images, and a complete match through the winner crown, rays and three badges. Controlled kill-feed events exercised Double, Triple, Rampage and Leader Down. The iPhone 13 landscape simulator showed the touch scoreboard and its downed rows, opened the board on hold and closed it on release. Settings opened and closed, and Leave returned to the lobby. Studio returned to Edit mode and the default viewport. The published experience remains on its previous version.
