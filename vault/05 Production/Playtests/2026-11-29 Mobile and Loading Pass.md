# Mobile and loading pass (2026-11-29)

Owner (phone, live): "I die, and then it goes back to the loading screen … I don't have any hands, I don't have a gun, and I can move around, but I can't shoot"; "at the start of a round … my picks for abilities and everything does not load up … it looks like my game kind of restarts"; the gun selector sits over the power cards; task text leaves its box and the panel shows on every kill; movement on a phone, and with the Operator, feels bad. The sniper-first match from the [Funnel Readout](../Funnel%20Readout%202026-11-29.md) is **on hold** (owner: a sniper is something you work up to).

Studio only: scripted matches, the phone layout switch, lag and slow-avatar switches. **Not tested: a real phone, a live server, two real players.** Not published.

## 1. No hands, no gun (the big one)
**Cause, reproduced.** Two faults that meet when the player's own avatar body is slow to build (live log 2026-11-29 07:24 UTC, v1515: `fighter not here yet, covering … Countdown`; it looked like over 40 s there):
1. `MatchService.onArena` / `inView` accepted **last round's body**. With the own body not built, every spawn waited `ownWait` 4 s while the survivor's old body passed the checks, so the round went live and the body was swapped about 0.3 s into the fight.
2. The client's `WeaponController` cleared the loadout when the old body was removed. The server sends the new loadout the moment it makes the body, so it arrived **before** that and was wiped. Nothing asked again until the next select.

| Same run, like for like (Snowpeak4 2v2, 0.7 s lag, own body never ready, fast lock-in, surviving every round) | Rounds with no gun at GO + 1.2 s |
|---|---|
| Old code | **4 of 5** (every round after the first) |
| New code | **0 of 5** |

More new-code runs, gun in hand at every GO: 5 of 5 (Arena, own body 40 s late), 6 of 6 (Snowpeak4, 0.7 s lag, own body 60 s late, winning and losing), 7 of 7 (0.35 s lag, own body 25 s late, winning and losing, fast and slow picks), 4 of 4 (a new player's first match, 0.5 s lag, own body 45 s late). Back in the lobby each time.

**Fixes**
- `MatchService`: `roundBody`, the body made for this round, is the only one that counts. The own body is waited for once a match (`ARENA_SPAWN.ownWait` 4 → 2.5 s), then the plain one is used until it's there. With no body built at all, the living one carries on, healed and moved.
- `CharacterService`: own bodies are retried in the background (`Avatar.OWN_RETRY` 2/5/10/20/40 s) and improved ones replace the kept one (missing hats or hair, a failed avatar fetch); broken ones are never kept; oversized heads are swapped once on the template; bodies are `PersistentPerPlayer` for their owner; going home never waits on Roblox's load.
- `WeaponController`: only this life's body ends it, every new body asks for its loadout, and a living fighter with empty hands re-arms itself within a second (logged `empty hands, arming again`). `WeaponService` answers by arming a living player who holds nothing (rate-limited as before, 2/s).
- `DraftController`: the screen follows the state (open while the pick runs and its cards are here) instead of the order messages arrive, and a pick with no cards asks for them (`no cards yet, asking`).
- Match end: the winners' bodies are waited for (up to 2 s) before the match is hidden, every fighter's look preloads once a match, and the death fall (2.63 s) now fits the 2.0 s round end (1.95 s).

**Live check after publishing:** F9 → client log. `empty hands, arming again`, `no cards yet, asking` and `fighter not here yet` should be rare; server `own body built` shows how long avatars really take.

## 2. Draft on phones
The gun strip was placed from the top of a canvas that shrinks with the screen, so it landed on the cards on **every screen that isn't 1080p**, not only phones. Now it is placed from the centre. On a phone it is a rail left of the cards (44 px chips at 844x390, 39 px at 667x375 with the rail), the cards are 20-40% bigger (card words about 13 px, were 6-8), and it stays under the score bar. No outlines. Calculated for 844x390, 667x375, 932x430, 800x360 and 1024x600; seen at a 16:9 phone layout only.

## 3. Tasks
Every label has a box it wraps and shrinks into (the last set's bonus line ran 45 px out of the panel at 1080p). Phones get bigger words and a wider, higher panel. In a match it shows only at a round's end when a task moved, and once in round 1's 3-2-1; never in a fight.

## 4. Movement and feel
| What | Before | After |
|---|---|---|
| Camera behind a stop from 22 | 0.69 studs, 0.55 s | 0.16, 0.10 s (simulated 60 fps; PC too) |
| ...a strafe reversal | 1.19 studs | 0.28 |
| Stick | snapped to the thumb every frame | eased (about 0.03 s): 0 → 15 in 0.2 s, stop in 0.09 s (measured) |
| Run / walk line | one hard line at push 0.6 and 81° | 0.55 to start, 0.4 to keep; forward 0.15 / -0.02 |
| AIM toggled on while the gun is down (bolt, reload) | slowed and no run the whole time | no effect until the gun can come up |
| Deadeye (Operator) | run 18.7, scoped 5.4, aim 0.38 s | run 20.2, scoped 7.4, aim 0.32 s |
| Scoped turn, fast swipe | 0.20°/px | 0.30°/px (calculated) |
| Fine aim | read one frame's swipe speed | read over 0.045 s |
| Auto shoot | shot while running, run spread | stops the run like a press |
| Slide while AIM is toggled | a short duck | drops the aim and slides |
| Latched crouch | stayed under a full push | stands after 0.4 s of full push ahead |
| AIM between guns | carried over | cleared |

Not changed (owner's taste, [Bugs & Ideas](../Bugs%20%26%20Ideas.md)): a weapon swap button near the thumb, auto ADS, aim assist while strafing.
