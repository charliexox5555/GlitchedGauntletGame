# Duel first, December 3, 2026

Owner decision (Dec 3): **duels are the main mode again.** A brand-new player goes straight into a Beginner 2v2 search on arrival. Free-for-all and TDM stay on every public lobby server (no separate arcade place), under the duels in PLAY and through the portal. Why: [Analytics Review 2026-12-03](../Analytics%20Review%202026-12-03.md) (Arena: 80% of new players never see a match end; duel matches are finished 71% of the time).

## What changed (code, synced by Rojo; not published)

- `Config/Onboarding`: `SIDES = { on = true, duel = 1, practice = 0 }` (every new save on the `duel` side), `PLAY_SHORTCUT_BELOW = 1` (PLAY queues Beginner directly until the first match), bubble "Play your first duel!".
- `Shared/Onboarding`: `duel` is a valid side; `sideFor` deals duel first; `firstArenaDue` never for duel.
- `FirstSessionService`: a fresh duel-side save is queued for Beginner 2v2 as soon as its body stands in the lobby (waits up to 20 s; uses the side just decided, because the save gets it in the background). On a reserved (hosted) server it only labels the side so the match's own steps carry Field 3.
- `QueueService.joinFor(player, mode)`: the server's own search, same checks as PLAY.
- `Telemetry`: new funnel **`FirstDuel_v1`** (Put on a side → Search started → Match found → Match server reached → R1 live → R1/R2/R3 done → First match saved → Second match live → Second match saved → Third match live), from the same steps as Onboarding_v4 with its saved-match windows. `FirstArena_v2` now counts only the practice and straight sides. 10 funnels, the Roblox cap.
- Admin panel: **DUEL FIRST** next to ONBOARDING 1 / 2.
- **Studio (save the place):** `ServerStorage.LobbyUI.PlayMenu`: DRAFT DUELS row on top (tiles at y 362), `ArenaTitle` "ARENA · FREE FOR ALL" and the Arena card below (y 762).

## Playtest (Studio, fresh save, duel side, idle player, video captured)

| t | What happened |
|---|---|
| 0.0 s | Save ready, put on the duel side, **search started** |
| 6.2 s | Match found (bots after 4 s) |
| 6.8 s | Loading screen closed (the player sees "match found", not the lobby) |
| 8.3 s | In the match, Arena map |
| 8.5–19.8 s | Draft screen (Frost / Molly / Heal Orb), 10 s timer |
| 19.8 s | **Round 1 live** |
| 34 s | Round 1 lost (idle) → comeback Glitch card |
| 253 s | Round 9 still going (idle player; enemy bots fell to level 0.00, the bot ally carried) |

Bugs found and fixed: the first version never queued (the save had no side yet, and the body wasn't in the lobby when the save loaded), and FirstDuel's "Second/Third match live" fired in round 1 (MatchService sends live, live2 and live3 together).

## What a new player sees, by the 30-second rule

1. **0–8 s:** fine. Search, found, in.
2. **8–20 s: a 10-second card screen before they have moved once.** Three cards, small text. This is the first thing the game asks of them, and it's a reading task. Biggest first-minute risk now. Options: round 1 of a player's first match skips the pick with Frost already on (`SCRIPT` with `select = "none"`, `kit = { "Frost" }`; the machinery exists, emptied 2026-11-29), and the first real pick comes after they've fought once.
3. **Death = 20–40 s of spectating** in 2v2. Round length is fine; dying early is the dead time.
4. **Bots walk chest-to-chest** with their target (seen while spectating: the screen filled with the other bot's hair). It reads as a bot. Worth a minimum engage distance in Bots/Brain.
5. The red damage arc is by design (RIVALS, 2.5 s hold).
6. Match length: first to 4, ~25–40 s rounds plus ~10 s drafts. A real new player's first match should be ~2.5–3.5 min.

## Owner questions (Dec 3)

**Is it the name?** Not mainly. Home play-through is 2.04% (65th percentile) and the 3.9% you see on the page is fine: people click. The drop happens after they're in, which a name can't fix. "Draft Duels" does promise strategy (drafting) more than action. If it changes later, test it as a page A/B (name + icon) once D1 is better, so the new players land in a game that keeps them.

**Is it the bots?** Partly, but not as "bots exist". Real people are rare at this CCU, so bots are the game for now. What matters is that bots *play like people*: spread out, take cover, don't hug, miss sometimes, use powers. That's cheaper than traffic.

**The fantasy:** the strongest thing the game has is the *draft between rounds*: you get stronger every round in your own way. Right now a new player meets it as a reading screen before any fun. The fix is order: **fight first, then draft**, so the first card pick is a reward ("you lost the round, here's a comeback power") instead of homework.

## First-match fixes (Dec 3, built after the owner's go)

- **No pick screen in round 1 of someone's very first match, Frost already on.** `Config/Onboarding SCRIPT[1] = { roundsToWin = 4, rounds = { [1] = { select = "none", kit = { "Frost" } } } }` (the machinery from Nov 29: DraftService deals the kit, MatchService skips the screen with 1.5 s + the 2 s countdown). The first card pick now comes after round 1, as a win or comeback card. With the script on, ModHudController's unused-power pulse is on for that match too.
- **"USE YOUR POWER · Press Q for Frost"** on the match band in a duel-side player's first duel only (`CUES.duel`, ArenaCueController's POWER cue; goes once Frost is used, or after 14 s on screen). The band stays under the duel's score bar: MatchHudController now lifts it to the top only in the practice lane.
- **Bots keep personal space:** inside `BotsConfig.ENEMY_GAP` (4.5 studs) a bot steps back, at up to `ENEMY_GAP_PUSH` (1.4) times its move, over any route it follows (routes used to win: Hunt and long Engage paths ran them into their target). Not with a knife out.

Studio, fresh save, duel side: **round 1 live at 10.5 s** (was 19.8 s), GET READY with Frost in the HUD, the cue under the score bar, the first pick after round 1 (ACE → Molly / Roller). Enemy pairs over 45 s of live play (this match plus the Studio arena's 10 bots): 3 of 38,804 samples under 3 studs, closest 2.0 studs. No before-measure was taken, so this shows the gap holds, not how much it changed.

## Next (ranked)

1. Publish this, read `FirstDuel_v1` and D1 for 3–4 days against the Dec 1–2 arena cohorts.
2. After the first match: Play Again as the big button (one press to match 2).
3. Real-phone check of the duel-first path (touch: the cue says "Tap Frost").
