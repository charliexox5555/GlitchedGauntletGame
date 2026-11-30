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

## Artwork review (2026-11-29)

Built-in ImageGen produced the five subjects. The exports use a shared charcoal backdrop and an 11 px ring, with a magenta ring for Glitched. Every subject fits inside the center 80% circle. First Win uses the gold trophy from the brief.

[64 px circular preview](../../art-source/badges/Preview-64.png) · [Welcome](../../art-source/badges/Welcome.png) · [Practice](../../art-source/badges/Practice.png) · [First Win](../../art-source/badges/FirstWin.png) · [Season 1](../../art-source/badges/Season1.png) · [Glitched](../../art-source/badges/Glitched.png)

All five exports were checked as 512 × 512 RGB PNGs and reviewed together at 64 px. StyLua, Selene and the Rojo build passed with the existing config. Roblox's public list for experience `10772880160` was empty during the check and the free quota endpoint returned five. Owner artwork approval is pending before creation.

### ImageGen prompts

The subject request for each icon followed this shared prompt. Welcome used the approved [Draft Ticket plate](../../art-source/ui/draft-duels/draft-ticket-lobby-gold/ui/ticket-plate.png) and Season 1 used the [Season Pass icon](../../art-source/ui/lobby-icons/pass_v2.png) as references.

> Use case: stylized-concept. Create one premium achievement-icon subject for the original Roblox game Draft Duels, on genuine transparent alpha. Square canvas. The subject will be composited into a circular charcoal badge later. Include only the fully visible isolated subject, centered with empty space on every side. Use a slightly elevated three-quarter view with front face dominant, upper-left hard studio key, softly lit front, darker right-facing planes and crisp planar bevels. Clean, chunky low-poly 3D game render, simple strong silhouette and broad high-contrast color blocks for 64px. Solid painted or satin-metal game materials. No ground, floor shadow, outer ring, frame, neon contours, bokeh, texture noise, text, small ornamental clutter, watermark, or background.

**Welcome**

> The reference is the approved plain Draft Ticket logo plate and supplies the exact shape idea: a wide yellow-gold admission ticket with one deep semicircular notch cut from the middle of each short edge, two notches total. Render this as one thick, chamfered gold token, rising to the right at a 13-degree tilt. Broad, nearly flat yellow-gold #FFC83D face with restrained planar golden shading, visible warm darker thickness along lower and right edges, clipped outside corners and a single short ivory glint on its top-left face. The broad face is blank. No stamped design, coin, lettering, perforation line, or extra holes.

**Practice**

> Show one faceless crimson-red blocky training rival frozen in chunky pale blue ice. The rival has one cubic chamfered head, one rectangular torso, two plain rectangular arms and two short separated rectangular legs. All body parts are solid red and clearly recognizable. Slightly asymmetric braced standing stance with the entire head clearly red. Ice splints and 4 or 5 big pale-blue #7FD8FF faceted crystals wrap the lower torso and legs, with one shard on either side. The ice is a unified frozen shell around the rival from ankle to waist, with translucent broad cyan planes, leaving the face, shoulders and most of the red chest easy to read at 64 pixels. No pedestal or full ice cube; no loose specks, weapons, hands with fingers, face, helmet, or clothing details.

**FirstWin**

> One chunky gold winner's trophy cup, an original simple game icon. Broad trapezoid bowl with thick chamfered lip, two clear symmetrical angular gold loop handles, short tapered stem, and a squat octagonal gold base. Dominant saturated amber-yellow #FFC83D and a couple of ivory-white bevel highlights on the lip and handles. Add one simple raised ivory lozenge on the bowl as a small secondary accent. Keep the trophy silhouette quite wide, substantial and stable. No confetti, starbursts, awards ribbon, lettering, numbers, engraving, or other objects.

**Season1**

> The reference is the Draft Duels Season Pass icon and supplies the exact silhouette and motif: one squat angular purple shield-like plate with a chamfered top and a centered pointed bottom, and two stacked upward-facing wide chevrons. Retain the two recognizable chevron shapes in satin gold, #FFC83D, on the back plate in rich violet #8A5CFF. Place one single clear chunky digit "1" in warm ivory with a thin dark-purple inset for contrast, centered prominently on the lower front, underneath the two gold chevrons. Keep both chevrons completely visible in the upper portion, and size the digit to about one third of the icon's face height. No other numerals, symbols, or text. No outside ring.

**Glitched**

> Show one upright Draft Duels power draft card with two clipped corners, turned slightly clockwise, split into three large horizontal sections offset sideways at two clean glitch tears. The top slate card slab shifts right, the middle slab shifts left, the lower slab shifts a little right. Build the face in rich charcoal-violet (clearly lighter than a charcoal background), with a single raised split angular lightning glyph as its power sigil. Use high-saturation magenta #FF4FD8 across the upper sliced face and green #3FD68A across the lower sliced face. Let both colors also appear as broad, plainly readable material slices at the cuts. Keep the card shape and thick bevels readable, with no thin noise, flying pixels, bloom or luminous neon outlines. No words, numbers, playing-card suits or symbols apart from the central power glyph.

## Final art (2026-11-29, late)
The owner wanted fuller pictures. `art-source/badges/make_badges.py` puts each subject on its own scene with a bevelled rim that fills the circle: **upload `art-source/badges/final/*.png`**, not the first exports. Welcome uses the Draft Duels logo. **Created 2026-11-29, free, enabled:** Welcome 442201979869592, Practice 2480391991207977, First Win 1094260133084195, Season 1 3701221098770889, Glitched 4272923443784736 (in `Config/Badges`). Nothing left to do here; don't create them again.
