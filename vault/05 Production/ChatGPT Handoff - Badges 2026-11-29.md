# ChatGPT handoff: badges (2026-11-29)

The game code already awards five Roblox badges. **Your job: make the five pictures, create the five badges on Roblox, and put their ids in one file.** Nothing is awarded until an id is in.

Experience: **Draft Duels**, `10772880160` (place `71551303511506`). The first five badges in a day are free; a sixth costs 100 Robux, so make each one once. If Roblox shows any price, stop and ask the owner.

## The five badges
Use these names and descriptions exactly (they match `src/shared/Config/Badges.luau`).

| Key | Name | Description | Earned when | Picture |
|---|---|---|---|---|
| `Welcome` | Welcome to Draft Duels | Join Draft Duels for the first time. | their save loads (everyone who plays, old players too) | The **Draft Ticket**: the gold ticket with its two notches, tilted, a small shine. No words on it |
| `Practice` | Ready to Duel | Finish the practice duel. | the first-join practice duel is won (skipping doesn't count; a replay in the Range does) | The red rival frozen in ice: a blocky red figure in pale blue faceted ice crystals |
| `FirstWin` | First Win | Win your first match. | one saved win (players who already have one get it on joining) | A chunky gold trophy cup, or the gold fighter with one arm up |
| `Season1` | Season 1 | Unlock the Season 1 Premium Pass. | the Season 1 Premium Pass is owned | The Season Pass double chevron in purple and gold with a bold **1** |
| `Glitched` | Glitched | Win a match after picking a Glitched power. | that match is won | A power card split and offset sideways, magenta and green slices, dark behind |

## Pictures
- **512 × 512 PNG**, one each. Roblox crops to a **circle**: keep everything important inside the middle 80%, fill the corners with the background.
- One set: same camera, light and border. Dark charcoal background (`#10141B` to `#1E232C`), one bold subject, thick shapes that read at 64 px. A plain ring in the badge's colour just inside the circle.
- Colours: Welcome gold `#FFC83D`, Practice ice blue `#7FD8FF`, First Win gold with white, Season 1 purple `#8A5CFF`, Glitched magenta `#FF4FD8` + green `#3FD68A`.
- Match the game: chunky, faceted, blocky Roblox fighters, the approved [Draft Ticket logo](../02%20Art/Draft%20Duels%20Logo.md) and [launch art](../02%20Art/Draft%20Duels%20Launch%20Art.md). No text except the "1". No photoreal, no neon outlines, no other game's characters or logos.
- Show all five together at 64 px for the owner's yes **before** uploading.
- Save them in `art-source/badges/` as `Welcome.png`, `Practice.png`, `FirstWin.png`, `Season1.png`, `Glitched.png`.

## Upload
1. Creator Hub → Creations → **Draft Duels** → Engagement → **Badges** → Create a badge. Name, description, picture from above. Leave it **enabled**.
2. Note each badge's id (in its page's address).
3. In `src/shared/Config/Badges.luau` replace that badge's `id = 0` with its id. Change nothing else.
4. Check: `stylua --check src` and `selene src` clean. Don't commit unless the owner asks; stage only exact paths.

## Already done in code (don't rebuild)
- `src/shared/Config/Badges.luau`: the list. An id of 0 is skipped.
- `src/lobby/server/Services/BadgeAwardService.luau`: checks and awards on lobby and match servers, retries twice, never blocks the game. Studio awards nothing; with Workspace `TelemetryLog = true` it prints `[Badges] <key>`.

## Done when
Five badges exist and are enabled on Draft Duels, their ids are in the file, and after the owner publishes, joining once gives **Welcome to Draft Duels**.
