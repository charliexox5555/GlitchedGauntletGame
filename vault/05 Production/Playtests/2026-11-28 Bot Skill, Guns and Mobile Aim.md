# Bot skill, bot guns and mobile aim (2026-11-28)

Owner: "the bots and/or game is too hard for some mobile players ... look at the performance of a player, and then get the right bots based off that, and also just improve mobile movement and control"; "bots should also be able to use and play with other guns, like not just the Havoc ... switch their secondary". Design: [Bots → Skill ladder and Guns](../../01%20Design/Bots.md#skill-ladder-and-guns-2026-11-28).

**Not tested: a real phone, real players of any age, 2v2 with two real players, and a live server.** Studio only. The "players" below are a script that aims, moves and fires through the real camera, movement and gun code on the client.

## What was there before
- One of Easy / Normal / Hard for every bot, from **account level** (under 5 Easy, under 20 Normal, else Hard), one step easier if half the players are on phones, one harder on a 3-win streak, one either way at a 2-round lead. Nothing looked at how the player actually did, and nothing was remembered. In Studio a set `BotDifficulty` was the only thing that won over it.
- "Hits per second" counted a sniper shot or a whole shotgun blast as one hit, so an easy bot's heavy guns were not easy. Rookie's 1.5 was really 2 (it compared whole hits).
- A bot rolled **one random pair for the whole match**. In a 1v1 that is one primary for every round; over many matches every gun comes up (10 primaries, equal odds), but a player sees it one at a time. I found no code path that gives only the Havoc, so the owner's view is most likely one gun per match; real new players also all carry it (it is the starter).
- In a 3v3 run on the old build (5 bots, about 680 bot-seconds): 4 different primaries, none changed between rounds, **1 gun swap** in total. The Shorty was treated as a pistol (it stood at 12-35 studs). Snipers did not wait for the scope.

## Difficulty, measured (Arena 1v1, Studio, scripted players)
**Every strength against every fixed level** (round wins; 1v1, random guns, 70 rounds):

| Player | Gentle | Rookie | Easy | Normal | Hard | Insane |
|---|---|---|---|---|---|---|
| Weak (0.7 s reaction, turns 70°/s, ±4.5° aim, never strafes) | 4/4 | 2/3 | 0/4 | 1/4 | 0/4 | 1/4 |
| Average (0.38 s, 180°/s, ±2°, strafes) | 4/4 | 4/4 | 2/3 | 2/4 | 2/4 | 2/4 |
| Strong (0.22 s, 420°/s, ±0.8°, strafes) | 4/4 | 4/4 | 4/4 | 4/4 | 4/4 | 3/4 |

Run before a sniper-bot fix, the weak player also beat fixed Easy 5-3 in one full match, so single matches swing with the guns; these rounds are the better sample. The old rule gave a new phone player Easy (the weak player won 0 of 4) and a level 20+ phone player Normal (1 of 4). Small samples; the trend is the point. The weak player would have met Easy or Normal until level 20, whatever happened.

**Full first-to-5 matches with the dynamic level** (level = the bot's, before each round; 0 = Gentle ... 5 = Insane):

| Player | Starts at | Result | Level by round |
|---|---|---|---|
| Weak | 1.11 (old test save) | lost 2-5 (read from the round log; the screen ended the run) | 1.11, 0.92, 0.59, 0.20, 0, 0, 0 |
| Weak | 0.9 | **lost 4-5** | 1.06, 0.88, 0.88, 0.97, 0.95, 0.69, 0.69, 0.53, 0.53 |
| Weak | 0.4 (their saved skill by then) | **won 5-3** | 0.56, 0.60, 0.53, 0.27, 0.27, 0.43, 0.43, 0.44 |
| Average | 1.5 | won 5-3 | 1.49, 1.60, 1.54, 1.54, 1.43, 1.43 |
| Average | 2.0 | won 5-1 | 2.16, 1.98, 1.98, 2.21, 2.46, 2.74 |
| Strong | 3.2 | won 5-1 | 3.36, 3.20, 3.22, 3.37, 3.58, 3.88 |
| Strong | 3.8 | won 5-1 | 3.96, 3.80, 3.80, 4.00, 4.25, 4.52 |

(The levels include the bot's own ±0.2 persona and were read right after each round's update.)

**Controller only, simulated** (12 matches, 400 runs each, the same code; a player with a "true level" splits rounds with a bot at it):

| Player | True level | First guess | Saved after 12 | Match 1 wins | Matches 6-12 wins | Rounds (6-12) |
|---|---|---|---|---|---|---|
| Young phone kid | 0.2 | 0.90 | 0.15 | 36% | 50% | 3.8 - 4.0 |
| Weak phone | 1.0 | 1.50 | 0.78 | 44% | 68% | 4.4 - 3.5 |
| Average phone | 2.2 | 1.50 | 1.90 | 84% | 72% | 4.5 - 3.4 |
| Average PC | 3.0 | 2.70 | 2.73 | 72% | 72% | 4.5 - 3.4 |
| Strong phone | 3.6 | 2.50 | 3.27 | 93% | 76% | 4.6 - 3.3 |
| Strong PC | 4.3 | 3.20 | 3.94 | 92% | 74% | 4.6 - 3.2 |
| Owner-level PC | 5.2 | 3.20 | 4.64 | 98% | 89% | 4.8 - 2.3 |

Run before the "round 1 counts half" change and the ceiling going 4.5 → 5, which only softens the first round and raises the top.

## Guns, measured
- **BigArena 3v3, about 10 rounds, the automatic pick, level about 2.5 and falling (an idle player):** seat-rounds by gun: Spectre 9, Phantom 6, Odin 5, Bulldog 5, Guardian 5, Vandal 5, Stinger 5, Bucky 4, Marshal 3 (Operator 0 in this run: rare at that level, none under Normal-ish). Sidearms: Shorty 7, Classic 7, Sheriff 6, Ghost 4. **31 gun swaps** during live rounds. Server cost 0.10 ms a frame for 5 bots (budget 1 ms).
- **Every primary forced, Normal bots vs the average player (24 rounds):** all ten fire and hit. The first build had a sniper that never got its shot off (it stood waiting for a hold after every bolt); fixed (it now holds only when the gun is ready, and moves between shots).

## Mobile: what changed and what was measured
Measured on the Studio phone layout with Touch forced (mouse as the finger).

| What | Before | After |
|---|---|---|
| Camera turn per thumb pixel, hip | 1.00° at any speed | 0.55° slow (under 35°/s), 0.75° at 120°/s, 1.00° at 220°/s and over (measured 0.55 / 0.75 / 1.00) |
| Same, Spectre ADS (72° view) | 1.00° (the zoom never slowed touch; the mouse had it) | 0.48 / 0.65 / 0.87 measured |
| Same, scoped 2.5x | 0.45° (WHILE SCOPED) | about 0.11° slow to 0.20° fast (calculated, not measured) |
| A head at 40 studs, for reference | about 1.7° wide | |
| Aim assist cone / inner | 7.5° / 2.5° | 9° / 3.5° on touch only |
| Pull hip / ADS, strafe tracking | 15% / 30%, 35% | 22% / 36%, 50% on touch only (same rule: only while the aim moves) |
| Auto shoot with a shotgun | fired at the gun's full 150 studs | 24 studs (the Pump's falloff starts at 29) |
| Stick: thumb travel to full speed | 29 px (an 844x390 phone) | 22 px (RIVALS: about 20) |
| New setting | none | Settings → TOUCH → **FINE AIM** (on): the slow-swipe part can be turned off |

Checked and fine: stick base stays under the thumb, 0.36 of the ring → 0.28 to start running, button sizes 37-86 px with gaps of 8 px or more between combat buttons (the ALT button is 3 px from Power 3, it only shows while a power is held; melee/quick melee 5 px), the auto reload after an emptied magazine.

## Needs the owner's taste (not changed)
- **Weapon slots are at the top right**, about 372 px (65 mm on an iPhone 13) from the corner: a phone player can't reach the sidearm mid-fight. A swap button near the thumb, or auto-swap to the sidearm on an empty primary with an enemy close, would fix it. Their own bots now do.
- **Auto ADS** (aim in while firing at range) and **aim assist while strafing without moving the aim** (rotational): stronger help, but both change what the aim does by itself; the owner ruled "only while the player moves their aim" in November.
- **Jump keeps its touch** (RIVALS does too): you can't turn the camera with the thumb that jumps.
- Smaller / bigger buttons for small hands: the layout editor covers it, but a young player won't find it. A "compact" preset would.
- A **kid-size first look**: a first-match prompt "PULL THE STICK / SWIPE TO AIM" (First Ten Minutes territory).

## Stalled bots, fixed
Two causes, both in `Bots/Nav`, older than this pass:
- **Seeing through a touching wall.** Roblox's Blockcast never reports a part its box already overlaps. A bot closer to a wall than half its 3.4-stud box saw "clear" straight into it and walked on the spot (`out=1.00`, standing still). `Nav.canMove` now adds a 0.6-stud cast that can't start inside anything.
- **A corner with no way on.** Straight ahead and 45 degrees either side blocked = it stood still (`out=0.00`), and a new route from the same spot hit the same corner. After 0.3 s (`Config/Bots.ESCAPE`) it now hops on if that clears the obstacle, else steps sideways or back for 0.55 s, then takes a new route.

| Test (Studio) | Before | After |
|---|---|---|
| Arena: bots put at the spots they stalled on | 220 tries, mean 0.55 s to leave, 6 over 2 s, worst 4.5 s, 1 watchdog trip | 259 tries, mean 0.40 s, **0 over 2 s**, worst 1.7 s, 0 trips |
| BigArena 3v3, about 6 minutes | 780 bot-seconds, 5 stalls over 1.5 s | 695 bot-seconds, **0 stalls** |
| Rooftops4 2v2 (stairs), about 4 minutes | not run | 349 bot-seconds, **0 stalls**, bots used every level (y 797 to 819) |

0 watchdog trips in the after runs. Cost: 0.22 ms a frame for 5 bots (0.10 before, budget 1). The other maps were not rerun.
