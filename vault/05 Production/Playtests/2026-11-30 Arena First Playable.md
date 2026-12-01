# Arena first playable (2026-11-30)

Step 1 of the [Arena Mode Plan](../../01%20Design/Arena%20Mode%20Plan.md). **Studio only, behind the Workspace attribute `ArenaTest`. Not published, no real phone, no live server.**

## How to play it
1. Studio, Draft Duels open, Rojo connected. **Save the place first** (the arena's screens are in `StarterPlayerScripts.UI`: `Match.ArenaTopBar`, `ArenaRespawn`, `ArenaBoard`, `ArenaKill`, `ArenaResults`, `Templates.Arena`).
2. Select Workspace → Attributes → add a **boolean `ArenaTest` = true**.
3. Play. In the lobby press **F7** (or the JOIN ARENA button top right).
4. Pick a card, LOCK IN, fight. Hold **Tab** for the leaderboard. Leave with the round LEAVE button top right, or F7.
5. Switch it off by deleting `ArenaTest` (or false): nothing of the arena runs then.

Optional Workspace attributes while testing: `ArenaStageTime` (number, seconds a stage lasts; 60 without it), `ArenaFighters` (number, fill to this many, up to 16), `ArenaNoIdle` (boolean, no 45 s idle trip home).

Two players: Test → Clients and Servers → 2 players, F7 in each.

## Tested (Studio)
| What | Result |
|---|---|
| A full match start to end and into the next, many in a row (solo, 10 to 60 s stages) | pass, no script errors |
| Two clients (`StudioTestService`, its own server process): A from the start, B late at stage 3 | B picked two on the way in, was owed the rest (1); 10 people and bots together |
| Leave to the lobby and come back in the same match | same powers and levels, kills and deaths kept, picks owed went up meanwhile |
| Leave with cards open and come back | the selected card was taken, no new cards |
| Leave while down; leave on the results | pass, the lobby clean, no cutscene left behind |
| Standing still, dying and respawning without touching anything | sent to the lobby after 45.9 s |
| Both through the intermission into match 2 | fresh kits, first pick made while the map loads |
| Kills, doubles, YOU LEAD, cutscene with the top three, results | looked at in recordings and captures |
| iPhone 7 and 1080p | way in, pick, HUD, respawn strip, leaderboard, results reviewed |
| iPad (9th gen) | pick, HUD, leaderboard, next map (before the new results screen) |
| Rules (`tools/checks/arena_rules_test.luau`) | pass |
| **Switch off:** 2v2 draft (cards, Glitch round, comeback card), 1v1 to the end screen, the practice lane from the first hit to DUEL WON | as before, no errors |
| `stylua --check src`, `selene src`, `rojo build` | clean |
| Independent code and remote review | 13 findings (races on leave and spawn, cursor, look pool), all fixed |

**Server time** (two-client test, server in its own process, work from the frame's start to the end of Heartbeat; the limit is 12 ms):

| | Average | p95 | p99 | Bots' share |
|---|---|---|---|---|
| Lobby, arena idle | 1.3 ms | 3.8 | 4.5 | none |
| 10 fighters (8 bots) | **2.7 ms** | 4.3 | 5.5 | 0.4 ms |
| 16 fighters (14 bots) | **3.9 ms** | 6.4 | 10.5 | 0.8 ms |

Single spikes to 28 and 44 ms (map load, avatars) were not chased.

## Second pass (2026-11-30, night, after the owner's answers)
- Dash used, two kills in one life: back, and not before; a respawn fills it. Sixteen knife kills: each victim one kill down, never below none, KNIFED shown; the strip, the skull on the slot and the cards looked at on 1080p. Nothing heals. A 1v1 to 3-0 with powers: `PER ROUND` on its cards, no arena pieces, no errors. ChatGPT's 22 icons are in and were looked at in the same runs.
- **Seen: a long life runs out of bullets** (30 + 120 gone, NO AMMO), because ammo only refilled on a respawn. Now a kill puts one magazine into the reserve (owner): nine kills, 90 → 120 each time a magazine was missing, nothing past 120, the magazine untouched, client and server counts equal, no errors. Not tried: killing in the middle of a reload, a shotgun, a pistol kill.
- Not run again: two clients, phone.

## Third pass (2026-11-30: powers by kills or time, lobby vote, three maps, kill combo, eliminated card)
- **Two clients, three matches and a fourth started, no errors:** both voted and came in on the winning map; one left on the results and pressed join again (in); SIT OUT and JOIN; one sat out (9 bots and the other played on), joined late; both sat out (arena stopped, vote gone, no bots left), one came back in alone. Wrong votes (a number, a map that isn't on the ballot, a word for a boolean) did nothing.
- **A charge at a time:** Dash level 3 used twice, one grant: one charge, client and server.
- Dockyard, Canyon and Foundry loaded, spawned, bots fought on all three. DOUBLE, TRIPLE, QUAD and RAMPAGE recorded and looked at frame by frame. Desktop and iPhone: vote, reveal, kill words, card. A 1v1 pad duel to Live with a power: no arena pieces, no errors.
- An independent review's findings were all fixed (queue state read from the wrong place, the cursor hidden on the cards after the eliminated card, a vote left behind when the arena is stopped, voter ids that told bots from people, smaller ones).
- **Not run:** timed powers were not re-timed (their code is unchanged), real fights on the new maps by people, iPad, gamepad, the vote with a menu open, the new respawn button with a real press.

## Fourth pass (2026-11-30, the owner's notes)
- **Powers on the ground on the way in:** the first match ran about 10 s while its first player picked (measured: 32 bullet holes, a Roller, kills on the board). It waits now: no bodies, objects or effects when the first body appears; a later match was already clean.
- **Hand and secondary on the death screen:** a swap pressed as you go down came back from the server after it and drew the gun. A dead body draws nothing now (`WeaponController`, duels too); the late message was sent 0.1 s after a death and no gun appeared, the next life had its gun.
- **The eliminated card no longer comes back after a pick.** Voters' faces land anywhere on a card's picture. FIGHT says the map and MOST KILLS WINS (it said ROUND 2, LOADOUT). Nobody is shown as down on their way in. Over an open menu the vote is a small bar at the very top.
- Two clients through the whole third-pass list again: the same results, no errors. Space on RESPAWN: back at 42% of the bar. iPad: card, vote, vote over the Shop.

## Not tested
- LEADER DOWN, the streak words and LEAD LOST on screen; the kill words on an iPad; a gamepad.
- How often people are eliminated within 3 s of spawning (the plan's aim is under 3%).
- A real phone (frame rate and thumbs), a live server, more than two people, more than one hour.
- Leaving the **server** and rejoining it: Studio's test players get a new UserId each time, so only lobby and back was run. It is the same code, keyed by UserId.
- Parties, and a duel queue popping while somebody is in the arena (the arena lets go of them; not run).

## Seen on the way
- **Bots' looks:** the pool held 4 stored faces for 9 bots, so three winners shared one face. The arena now builds 16 looks from everybody in the server before anybody joins; nine different ones in the check.
- The arena's top bar first showed over the duel clock (every match mounts these screens): all five start switched off now.
- Rojo's plugin in Studio stopped taking changes with a stack overflow of its own after a long session; reconnecting it (or restarting Studio) clears it.
