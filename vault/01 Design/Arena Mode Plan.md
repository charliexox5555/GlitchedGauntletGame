# Arena Mode Plan (2026-11-30)

The new main game: a drop-in free-for-all where you grow a power build as you go. Status: **approved by the owner 2026-11-30; step 1 (first playable) built, Studio only (`ArenaTest`), for the owner to play: [§18](#18-step-1-as-built-2026-11-30).** Why: [Deep Dive 2026-11-30](../05%20Production/Deep%20Dive%202026-11-30.md).

**D** = the owner decided (2026-11-30). **P** = proposed here, the owner can change it.

## 1. In one line
Drop in, fight, die, come back with a new power, get silly, see who wins. Six minutes, then again.

## 2. Where it runs
| | Where |
|---|---|
| Arena (the main game) | **The public servers (D).** Same server as the lobby, its own match instance, so joining is instant: no queue, no teleport |
| Duels (1v1, 2v2, 3v3) | **Private reserved servers (D)**, by teleport, the queue as it is today |
| Duel a player you clicked | Private reserved server for the two (D) |
| Arcade (gun game, rotating guns) | Its own server type, later (D) |

- Public server size 25 → **16**, so each server is one lively arena. The owner lowers it at release (D).
- The lobby's Duels bays and pads go. **A portal stands there (D).** Walk in = join the arena.

## 3. A match
- **Free-for-all (D).** Up to 16 fighters. Bots fill it to 10 and one gives up its seat for each person who joins (D). Bots are never shown as bots (locked).
- **Six stages of 60 s (P), one after another, no stop.** A small "STAGE 3" on the clock, a short sound; the fight goes on.
- **Most kills wins: a deathmatch, no points (D, 2026-11-30 evening).** Assists are shown and decide nothing. Falling off the map takes one kill away, never below none (P). A tie: whoever got there first wins.
- The leader wears a crown everyone sees (P).
- **A kill heals nothing (D, 2026-11-30 night).**
- **A kill gives back ammo (D): one magazine into the reserve** of the gun that made it (a knife or a power: the primary), never past a full reserve; the magazine in the gun stays as it is (`KILL_AMMO_MAGS`).
- **Killed with a knife: you lose one kill (D, 2026-11-30 night)**, never below none.
- **Powers come back by kills or by time, one charge at a time (D the idea, P the numbers; 2026-11-30, third pass).** Table: §18. At level 3 an assist counts too. A respawn fills everything.
- Respawn 3 s (from 1.2 s for whoever presses RESPAWN), or as long as the power pick takes, 8 s at most. Spawn away from enemies and out of their sight; 1.5 s shield that ends when you shoot.
- Join any time, leave any time, no penalty. 45 s without input: back to the lobby.

## 4. Powers come when you die (the owner's rule, D)
- **Nothing pops up while you play.** Each stage that starts owes you one pick. You get it on your **next death** after that, on the respawn screen. **Not every death gives one (D):** die again in the same stage and you just respawn.
- **You keep every power you drafted for the whole match (D).** Leave and come back to the same match, the lobby or a rejoin: same powers and levels, and the picks owed since (D). Kept per player per match on the server; gone when the match ends.
- **Start:** one power, picked on the way in (D).
- **The picks:** the first on the way in is stage 1's; stages 2 and 3 a new power each (Q, E, T filled); stage 4 on, upgrades (level 2 A or B, level 3).
- **Owed picks wait.** Not died yet? They add up, one per death, never lost. The HUD shows a quiet "POWER READY · ON RESPAWN" (P).
- Why it is good: dying is never only bad, and the player who never dies is the one without the new power. The leader is kept in check without a rule anyone has to read.
- **Glitched powers turn up in normal picks (D), no Glitch Round (D).** A level-1 power has the usual chance of a Glitched card from stage 3. The bottom third of the table gets one for certain at stage 4 (P, the underdog rule duels have).
- **Late joiners** pick two at once on the way in, and are owed the rest (P). A returning player gets theirs back instead.
- The respawn screen: your killer's name and what they used, three cards, LOCK IN, 8 s, then the first card is taken. Nothing owed: just the 3 s count.
- Everyone starts a match with no powers. Nothing carries over.

### Screens (D)
- **Top bar:** the timer as it is. Either side of it one row of **single square player cards**, best score first, up to ten; yours always shown, marked. **The leader wears a small crown on their card.** A card dims while that player is dead.
- **Tab leaderboard:** rebuilt for one list: place, crown, portrait, name, level, kills, deaths, assists, the powers they hold. No teams. Touch: the same list from the scoreboard button.
- Build as real ScreenGuis the owner can edit, `gauntlet-ui-style`, checked on iPhone 7, iPad and desktop.

## 5. Guns
**Your own (D): Locker primary, sidearm, knife, with skins.** Ammo refills on respawn. Shop, skins, gun levels and the pass keep their worth. Rotating guns: later.

## 6. Between matches (D: a slow intermission)
About 37 s: **the duels' final cutscene with the top three (D, 2026-11-30 evening), the winner named big over its last pose, and your own line** (12 s) → **everybody is in the lobby and votes on the next map there (D, third pass): three maps, never the one just played** (12 s, the winning map steps forward for 2.5 s) → whoever is going comes in to the first cards (10 s). Whoever played is in unless they press SIT OUT; anybody else in the lobby is in by voting or pressing JOIN; nobody in a queue is taken. Walking about the lobby is also the time to look at skins. With a second mode, the vote is mode + map pairs.

## 7. Modes
1. **Free-for-all** (first playable).
2. **Team deathmatch** (step 3): two teams, same powers, same clock, teams evened out by joins.
3. Later, arcade server: gun game, rotating guns.

## 8. Menus
- **Queues stay (D): 1v1, 2v2, 3v3 and Beginner 2v2, bots and all.** Bot fill 4 s → **30 s, in step 2, only once the arena is the main game (D)**: with nothing else to do, people gave up at 4.6 s. **Queue while you play the arena (P)**, so the 30 s are never spent waiting.
- **PLAY:** JOIN ARENA large at the top with the map and how many are playing; scroll down for the duel queues. Nothing to queue for the arena.
- **Click a player** (body in the lobby, or their row in the player list) → profile card → **DUEL** → they get ACCEPT / DECLINE (10 s) → both to a private server. Not while either is in a fight; one open invite at a time; can be switched off in Settings.
- Parties join the arena together; in team modes on one team.

## 9. New players
- **The training stays, as an A/B test (D).** By UserId: half get the practice, then the arena; half go straight into the arena with the same cues on the real fight.
- **Judged past the tutorial (D):** somebody who finishes it may stay longer, so its own finish rate decides nothing. Each player carries their side (A practice first, B straight in) on every event for good, and the two sides are compared **from the moment they were put on a side**, everyone counted, quitters in the practice too:
  1. first arena fight; first elimination; first pick
  2. minutes played in the first session (3, 5, 10, 20) and in the first day
  3. arena matches finished: 1, 2, 3, 5, 10
  4. came back: D1, D3, D7, sessions in the first week
  5. eliminations and deaths in the first match, powers used a match (does training make better players?), duels queued, first purchase
- Read two ways: per player put on a side (which flow is better for the game) and per player who reached the arena (does training keep them longer). Decided at 300 a side and 7 days, on first-day minutes and D1; the rest explains why.
- Beginner 2v2 leaves the first session. The first-gun offer and the pack stay after the first match. **Shop open from the first visit (P)** (today only 15-26% ever see it).

## 10. Maps
The owner picks which fit: they are built for two sides, and here there are none. What to look for:
1. Can you run in a loop, with no dead ends?
2. Cover from every direction, not only facing the other end?
3. Any place one person can hold everyone from?
4. Room for 10: roughly 200 x 200 studs up to 300 x 300.

| Map | Studs | First thought |
|---|---|---|
| BigArena | 282 x 236 | **in** |
| Dockyard | 204 x 234 | **in** (third pass) |
| CanyonOutpost | 234 x 286 (play area about 142 x 195) | **in** (third pass; the tightest with Foundry) |
| Foundry4 | 191 x 260 (play area about 152 x 194) | **in** (third pass) |
| Wharf, Rooftops4 | 306 x 320, 306 x 352 | look at sightlines |
| OldTown4 | about 200 x 220 playable; larger backdrop | **in** (Dec 1, 16 Arena spawns across streets, piazza and loggias) |
| Metro4, Greenhouse4, Snowpeak4 | long and thin | doubtful |
| Arena, Pier | about 100 x 150 | too small |

(Sizes are the colliders' bounds; some include backdrop.) Each chosen map gets 12 or more spawns spread round it (today 5 at each end). New big maps only after the mode is fun, concept first.

## 11. Progress and money
- XP and coins per match at its end, by time played and eliminations, so joining late or leaving is fair (P: finish 20, top three 30/20/10, 2 an elimination up to 30; bots-only half, as now). Leaving early keeps what you earned.
- Gun XP per elimination as now. A "win" = top three (P): First Win badge, streak.
- **Tasks change later (D).** Until then those that can't be done in the arena stay for duels.

## 12. Name
Top search results show no game called Draft Arena; Power Arena exists (a fighting game, few players). **Draft Arena (P)**. Until the mode is proven it stays **Draft Duels (D: fine for now)**. Name, icon, thumbnails and page text change together on one day, judged on Home PTR (0.83% now, the band is 1.4-3.6%).

## 13. How it is built
**New**
- `ArenaService` (MatchKit, its own loop, like LessonService): stages, score, spawns, owed picks, bots in and out, results, next map. Pure rules in `Shared/ArenaRules` (owed picks, score, places), tested on their own. Numbers: `Config/Arena`.
- `MatchHost.ARENA_SERVICES` and one always-on arena per public lobby server; players added and removed while it runs (`Context.addPlayer` / `removePlayer`, as the Range does).
- `ArenaSpawns`: scores each spawn by distance and line of sight to enemies.
- Client: `ArenaHudController` (clock, stage, top three and you, POWER READY), the respawn screen (the draft screen's cards), results and vote, the crown. The portal (`ArenaPortal` tag). PLAY menu's JOIN ARENA.
- `DuelInviteService`: validated, rate-limited remotes (security review).

**Changed**
- DraftService: deal one player at a time (today it deals everyone and keeps one shared round). Its card choice, checks and remote stay.
- One TeamId per fighter; `Teams` already treats different ids as enemies. Seven places assume two sides (`ScoreboardController`, `TopBarController`, `MatchEndController`, `MatchService`, `DevModService`), all duel screens: the arena has its own, duels keep theirs. Still to read: BotService targeting and spawn, highlights, spectate, `ModService` team-by-join-order.
- Telemetry: `Arena` funnel (joined, first elimination, first pick, 1 / 3 / 5 minutes, match end, next match), events for quits with stage, place and dead or alive, and the A/B side.

**Untouched:** guns, hits, powers, viewmodels, Locker, Shop, pass, saves, queue, duels.

**Limits to measure in step 1:** server frame under 12 ms with 10 fighters (9 bots) and with 16; phone frame rate on BigArena no worse than a 3v3; every remote through the existing validation and rate limits.

## 14. Steps
| Step | What | Done when |
|---|---|---|
| **1. First playable** (guess 2-4 days) | ArenaService, owed picks on death, respawn screen, spawns, score, bots, results, next match, on BigArena. Studio switch `ArenaTest`; duels untouched | a full match with two clients joining late and leaving, PC and iPhone 7 size, no errors; **the owner plays it and wants another, or we stop** |
| **2. Release build** (3-5 days) | Portal, JOIN ARENA, the owner's maps with spawns, first session and A/B, progress, telemetry, results and vote, reserved servers for all duels, pads out | checklist on a phone and a live private server; publish |
| **3. Social** (2-4 days) | Click to duel, team deathmatch, party join | two people can duel from the lobby in under 15 s |
| **4. Relaunch** | Name, icon, thumbnails, page, tasks, Shop pass | Home PTR measured a week before and after |
| **5. Later** | Bigger maps, arcade server, ranked duels | only past the stop line |

No ads before step 4.

### What is left before it can be released (checked in the code 2026-11-30)
**2026-12-01: points 1 to 4 are built** ([Release Build](Arena%20Release%20Build.md#build-as-built-2026-12-01)); 5 and 6 are the owner's. Team deathmatch and parties are in too.

**Must:**
1. A way in: JOIN ARENA in PLAY (today only the Studio F7 button) and the arena on by itself in public lobby servers (`MatchHost` starts it only in Studio with `ArenaTest`).
2. Progress: XP, coins, gun XP, tasks, First Win and badges at the end of a match. Today an arena match pays nothing.
3. Telemetry: joined, first kill, first pick, minutes, match end, next match, quits. Without it nobody can say whether it works.
4. New players: what they get first (the practice and then the arena, or today's Beginner 2v2 first).
5. A real phone and a private live server with several people: frame rate, joining and leaving, one hour.
6. Place saved, `main` pushed, published.

**Should, but can follow:** real people on Dockyard, Canyon and Foundry (spawn kills, campers); gamepad; the portal in the lobby; parties in together; all duels on reserved servers and the pads out; team deathmatch, click to duel.

**After it holds up:** name, icon, thumbnails, page text.

## 15. Keep going or stop
After step 2, two weeks or 300 Home players, whichever is later. Three of four: Home bounce under 60 s at most 15% (27%), PTR at least 1.4% (0.83%), D1 at least 7% (4.3%), playtime at least 10 min (5.8).

## 16. Risks
- **Nobody dies, nobody powers up:** strong players go long without a pick. Watch the share of owed picks never taken; if it is high, give two picks on one death.
- **Dying on purpose** for a power: a fall costs a kill; deaths otherwise cost nothing. Watch falls per match.
- **Spawn kills:** the spawn rule and shield; measure deaths within 3 s of spawning (aim under 3%).
- **Bots feel empty:** one server, one arena, so 13 people meet; bots only fill.
- **Two games to keep up:** duels get fixes only until the arena is judged.

## 17. Still open
- Which of the four maps stay, after the owner has played them.
- Settled (owner 2026-11-30): **the vote stays in the lobby.** Known cost: the lobby shows only real players: the bots' faces are on the vote cards, but their bodies are nowhere. Somebody who looks for the winner they just lost to won't find them.

## 18. Step 1 as built (2026-11-30)
(Since 2026-12-01 in every public lobby server, `Config/Release.ARENA_OPEN`; the Studio door is gone.) Code: [Code Map](../04%20Tech/Code%20Map.md) (ArenaService row). Tests and numbers: [Arena First Playable](../05%20Production/Playtests/2026-11-30%20Arena%20First%20Playable.md).

**Choices made while building (P, the owner can change each):**
- **Powers refill on a respawn, and in between by kills or by time** (`Config/Arena POWER_KILLS`; third pass):

  | Comes back | Powers |
  |---|---|
  | 1 kill a charge | Dash, Updraft, Flash, Smoke |
  | 2 kills a charge (1 at level 3) | Molly, Firewall, Frost, Shock Dart, Heal Orb, Stim |
  | 3 kills a charge (2 at level 3) | Roller, Electric Shock |
  | By time only | anything whose level has a cooldown: Recon, Recall, every Recharge upgrade (Molly 15/10 s, Short Wall 15/6, Shock Dart 15/6, Flash 15/6, Electric Shock 35/20) and the Glitched ones with one |

  So a Recharge upgrade is a real choice: it trades "kills bring it back" for a clock that runs whether you get kills or not. More-charges upgrades keep the kill rule, and each kill target met gives back one charge, counting from the first one missing. Each power counts on its own. The slot shows a skull and the kills left when empty, or the seconds; the cards say BACK AFTER 2 KILLS / BACK EVERY 15 S, and an upgrade says when it changes that.
- **A fall off the map costs one kill** (was −50 points). BigArena has walls all round, so it can hardly happen there.
- **A knife costs its victim one kill** (`KNIFE_COST`): KNIFED for the killer, YOU LOSE 1 KILL on the victim's strip, red on their card.
- **The 8 s pick starts when the cards open**, 0.9 s into the death camera, so a pick death takes 9 s at most.
- **Walking out with cards open takes the selected one**, so leaving never re-deals them. Coming straight back waits 3 s like a respawn.
- **Wild Trials stay in** (the third card can be a power you don't own, once a match), as in duels.
- **A bot that gives up its seat leaves on its next death**, so nobody vanishes mid-fight: for a moment there can be one fighter more than ten.
- **Public server startup (2026-12-01, owner):** free-for-all starts after the opening drafts, even before anyone enters the arena. If an arena match ends with nobody there, it starts another free-for-all on the same map and skips the results and vote. When there are people at the end, the next map still comes from the lobby vote.
- **The first pick of the next match** is made in the 10 s before it starts.
- **LOBBY is beside the settings button with its key (L / D-pad left), held half a second** (a tap is too easy to make in a fight); a phone keeps the round button. It is on the eliminated card and the results too.
- **Eliminated without a pick: a card** with who, with what, kills lost, LOBBY and RESPAWN (fills over the 3 s; Space / A / tap brings you back from 1.2 s). With a pick the strip over the cards, as before.
- **Bots vote like everybody else**; voters are only numbers in what clients get, so the data never says who is a bot.
- The first match of a server is on a random map. A match starts when the standing players finish their opening picks. When there are no players yet, the bots' first picks are enough. The opening draft has a 16-second limit, and the previous round's bodies and powers are cleared before it begins.
- Spawns are data (`Config/Arena MAPS`, 15 or 16 a map, a path between all of them checked), so the maps themselves are untouched.

**Kill feel (owner, 2026-11-30 evening: "more satisfying ... from kills"; third pass: the words "just pop up ... boring"):** the kill pop's ring and the rising tone climb through one life; the body bursts into shards with a ring; **sparks fly off the pop and a skull flies up into your card in the top bar, which lights up gold and jumps as it lands; a bar runs down while the next kill still counts as the same run; from the second kill a flame shows how many, beats faster as it burns down and warms the screen's edges; a word (DOUBLE / TRIPLE / QUAD / RAMPAGE within 4.5 s, LEADER DOWN, KNIFED, 5 / 10 / 15 IN A ROW) is a strip that wipes open, its medal slamming on with a ring, its letters dropping on one by one, then folding away** (`Util/ArenaCombo`); YOU LEAD / LEAD LOST. No hit-stop, no camera turn (Style Bible).

**Icons:** ChatGPT's 22 are in ([handoff](../02%20Art/Handoff%20-%20Arena%20Icons.md)).
