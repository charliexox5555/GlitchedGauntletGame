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

## Phone frame rate and the page (Dec 3, evening)

**Live:** phones (~55% of players) run at a median 25–35 fps (P50 by day: Nov 29 30, Dec 1 25, Dec 2 35); PC 63, console 45–52. Phone CPU per frame (dashboard): scripts 1.2–6.6 ms, networking 3–6.7 ms, physics 1.5–4.2 ms, animation 0.8–3.7 ms. That is 10–18 ms of a 28–40 ms frame, so rendering is the rest.

**Studio scene counts:** lobby workspace 17,906 instances: 8,196 parts, 284 lights (42 with shadows: Duels 26, Hub 13), 1,481 Textures (1,368 in the Range yard, 4,160 studs from the hub, so streamed out there), 195 SurfaceGuis (178 with no MaxDistance), 46 humanoids. Streaming: target 512, `StreamOutBehavior = Opportunistic`, match slots 1,773+ studs from the hub, so the lobby isn't drawn in a match. Heaviest map: OldTown4 (6,714 parts, 2,451 meshes). Studio can't measure a phone's GPU or the network (client and server share a process), so no device capture was possible.

**Shipped:** the automatic quality governor (`Shared/SettingsApply`) gets a third step: under 40 fps after OPTIMIZED LIGHTING and OPTIMIZED VFX, it also turns on OPTIMIZED TEXTURES (custom materials off) and draws no world SurfaceGui past `LOW_GUI_DISTANCE` (80 studs). Each step logs one fixed warning, `[Perf] C auto quality 1/2/3`, so the Error Report counts how many devices reach each step.

**Next for frame rate (needs the owner's phone):** in a live Arena match on the phone, type `/console` in chat, open **ScriptProfiler** (Client) and record 10 s, then **MicroProfiler** if available; screenshot the top entries. That tells scripts vs rendering vs network apart, which Studio can't.

**Thumbnails (live, Dec 3):** four images: blue vs yellow with an updraft swirl, a grinning avatar with a purple-glow sniper, a snowy sniper behind cover, a yellow figure with a big sniper. Three of four are snipers. The first item on the page is a gameplay video whose first frame is a "GET READY 1" countdown at a container wall. The v20 set (firewall, updraft tornado, shock dart) shows powers, which is the right direction.

**Owner's questions:** see the chat answer of Dec 3 (name: keep for now; thumbnails: show the power a new player gets first, with the gun they hold).

## Live check after the publish (Dec 3, 3:41 PM publish, read ~5 PM)

`FirstDuel_v1`, 174 new players: search 100% → round 1 live 96% → first match saved **67%** → second match **44%** → third **26%** (Arena-first was ~16% / 8–12% / 2–4%). Duel `Match` funnel: 240 matches, R1 live 99%, saved 72.5%. Matchmaking: 266 searches, 97% found.

**Problem found:** 20 players were spread over 23 servers. Every queued match, even one human with bots, reserved its own server, and players stay in that server's lobby after the match: alone, no Arena portal. **Fix (code):** a match whose real players are all on this public lobby server is now played on this server (`QueueService` → `MatchHost.hostHere`, Lobby Config `localMatchMax = 4` per server); matches with players from other servers still reserve a server. Studio switch `HostHereTest` forces the live path. Tested in Studio: matched → "here: plays here" → round 1 at 10.8 s → match end → back in the public lobby.

**Auto quality counter:** `[Perf] C auto quality 1/2/3` = 284 / 261 / 249 since the publish, so most devices step all the way down. Likely 30-fps-capped phones always under the 40 fps line; tune the threshold after reading by device.

## Stuck on "GETTING YOUR FIGHTER READY" (Dec 3, ~6:41 PM, owner's own join)

Owner's client log + server console: a join from Home to a public server sat on GETTING YOUR FIGHTER READY until the 30 s watchdog, then the void; the server logged `own body built charliexox555 +59.0s try 1`, with `Failed to load animation with sanitized ID` (the avatar's dynamic-head mood animation) and a failed mesh fetch. Another player on the same server: 0.3 s. A first spawn used Roblox's own `LoadCharacterWithHumanoidDescription` with no time limit. Live v1663 also logged `new body for a stuck screen` 4 times (52–140 s).

**Fix:** a first spawn waits at most `Avatar.FIRST_BODY_WAIT` (3 s) for the player's own body, then takes the plain body, else the shipped stand-in rig (`Server/Bots/FallbackRig`, no downloads); matches get the same fallback through `spawnBody`. When their own body is built, a lobby stand-in is swapped for it where they stand. `MatchBody.description` no longer copies `MoodAnimation`. Studio (`LoadTest = "none:20"`): body at 5.6 s, loading done 8.7 s, own body swapped in at 20.3 s; the rig itself spawned, moved and stayed alive. The owner's PC was also under memory pressure (4 Studio windows; Roblox unloaded its app UI).

## Next (ranked)

1. Publish this, read `FirstDuel_v1` and D1 for 3–4 days against the Dec 1–2 arena cohorts.
2. After the first match: Play Again as the big button (one press to match 2).
3. Real-phone check of the duel-first path (touch: the cue says "Tap Frost").
