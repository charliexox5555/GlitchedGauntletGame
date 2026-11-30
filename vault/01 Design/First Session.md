# First Session

What a brand-new player meets, in order (owner's approved direction 2026-11-29: [Claude Handoff](../05%20Production/Claude%20Handoff%20-%20First%20Session%20and%20Beginner%20Duels%202026-11-29.md)). Replaces the auto-queue, the bot-only first match, the hidden round 1 and NEXT MATCH of [First Ten Minutes](First%20Ten%20Minutes.md) §13. Built 2026-11-29, **not published**. Tests: [First Session playtest](../05%20Production/Playtests/2026-11-29%20First%20Session.md).

Join → practice lane → lobby, PLAY → Beginner 2v2 (real people first) → results, CONTINUE → lobby, first gun → full mode menu.

## 1. The practice lane

A private match instance in the lobby server (`MatchHost.startLesson`), one per learner, so several can be in there at once and nobody in the lobby is hit. It runs the real guns, hits, draft card, Frost and HUD code and **none** of the match loop: no StatsService, MatchEndService or ProgressionService, so nothing is scored, paid, saved or counted for tasks.

| Step | Cue (phone) | Moves on when |
|---|---|---|
| hit | HIT THE TARGET · "Drag to aim, then press FIRE" | one confirmed gun hit |
| pick | the real draft screen, Frost only, TAP on the card | the card is locked in |
| use | SLOW THE RIVAL · "Aim at the rival and tap Frost" | Frost has slowed the rival. A miss: TRY AGAIN, a ring under the rival, a fresh canister |
| finish | FINISH THE DUEL · "They're slowed. Shoot!" | the rival is down. Frost comes back if the slow runs out |
| done | DUEL WON · "Now play it for real" | 2.4 s, then the lobby |

- **Who:** only a save that did not exist before this build (`onb.lesson = "new"`, set when the first load finds nothing). Older saves have no field and are never sent there. `"done"` / `"skip"` are written once; leaving part way starts it again next join. If it can't start or the body never arrives (40 s) the player is in the lobby with PLAY.
- **Starts behind the loading screen**, so a new player never sees the lobby first. SKIP at any time (a button on touch; L or D-pad left with a locked mouse or a controller: the Range's leave control). Replay: the PRACTICE console in the Range (walk in, `LessonEntry`), which saves nothing.
- **The rival** (`BotService.setPassive`) is the training bot, Beginner red, named RIVAL; it never shoots, can't go down before the last step, and turns ice blue while Frost slows it.
- **Rival starts 11° right of the first view.** Straight ahead, a phone's AUTO SHOOT landed the first hit before the player touched anything.
- **The back wall is 10 studs behind the rival** (Frost's burst is 11): a level or long throw bounces back and still slows them.
- Words follow touch / keyboard / controller and the player's bindings. Numbers: `Config/Lesson`. Service: `Services/LessonService`. Screen: `Controllers/LessonController`, `UI.Match.Lesson`, and the match's own band. Geometry: `ServerStorage.Maps.PracticeLane`, built by `tools/studio/BuildPracticeLane.luau` from the Arena's own parts (5-stud module, two greys; 16 parts, no overlaps).

## 2. Back in the lobby: PLAY

One cue: the PLAY bubble "Play Beginner 2v2". The player presses it; nothing queues them on arrival any more (`AUTO_QUEUE_BELOW`, `LAUNCH_AT_ONCE` are gone). PLAY goes straight to Beginner only before the first match (`PLAY_SHORTCUT_BELOW` = 1).

## 3. Beginner 2v2: real people first

- The same cross-server queue as every mode. Four start at once; two solos go one a side; a party stays together (two solos and a party of two are a full 2 v 2: `Matchmaker.packFull`); three are 2 v 1 + a bot; a lone player starts with bots once the oldest ticket has waited **10 s** (`Lobby/Config` beginner `fillAfter`, was 5).
- **Bots say so:** "BOT " before the name everywhere in Beginner (`Config/Bots` `TAG_MODES`), and the searching bar counts down to the bot fill (`Lobby/Config` `SHOW_BOT_FILL`). This replaces the 2026-11-22 "don't say who is a bot" line **in Beginner only**; other modes are unchanged until the owner says.
- **One sequence for everyone in the match** (`MatchService.scriptIndex`): from the least experienced player. With someone's first match: round 1 deals Frost and Dash (Frost first: the lane taught it), round 2 a second power, round 3 the Glitched card; first to 4. Mixed groups play the same rounds and cards; a power not in someone's deck drops out of their cards.
- A round counts as human-opposed only if a real player on the other side has their fighter on their own screen when it goes live (`MatchHumans` event, "1v1" = one human each side).

## 4. After the first match

Results show one gold button, CONTINUE, to the lobby (the server sends a first-timer there whatever their client asks; with one in the match there is no rematch). The Locker pulses NEW GUN and opens on the **Prowler** with its price, the player's coins, UNLOCK (confirm → bought and equipped in one write) and **KEEP HAVOC**. It stays until one is chosen or the second match is played. Nobody short on coins or already owning a gun sees it. PLAY now opens the whole menu. The SURGE pack and Backpack stay at two completed matches.

## 5. The chosen gun from round 1 (every mode)

`Config/Loadout SECONDARY_ROUNDS` = 0, `Config/Match PHASES` = one phase (Loadout, flat 50 shield): the equipped primary is in hand at GO in every round, the equipped secondary and knife one switch away, bots the same. Kills are credited to the gun that made them, not the gun in hand when the shot lands (`Weapon/Damage` → `StatsService`), which is what `roo2_bothGuns` and `due3_secondary` count; a power's kill counts for neither.

## 6. Measuring it

`Onboarding_v4`: [Onboarding Funnel v4](../04%20Tech/Onboarding%20Funnel%20v4.md). First number to compare after publishing: first real match finished per new join.
