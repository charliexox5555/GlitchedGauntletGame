# Arena release build (brief, 2026-11-30)

The owner's answers after playing the arena, as one build list. **Work from this note**, not from the chat. (D) = the owner decided, (P) = Claude's proposal, use it unless he says otherwise. The mode itself: [Arena Mode Plan](Arena%20Mode%20Plan.md) (§3, §18 as built). Tests so far: [Arena First Playable](../05%20Production/Playtests/2026-11-30%20Arena%20First%20Playable.md).

**Goal (D):** the deathmatch becomes the main game; duels stay, smaller. Release with free-for-all **and** team deathmatch. Real phones and a live server: the owner, later.

**Owner playtest (D, 2026-12-01):** all duels, including those started on lobby pads, use reserved servers of the same place. Deathmatch runs in public lobbies. Private lobbies physically close the arena entrance. A running arena match continues after players leave while its server stays up. The multi-kill streak panel starts at two kills.

Two sessions build it, each with its own files: **Build** (§1 to §7, code and UI) and **Portal** (§8, Blender, lobby and effects). Build goes in the order below and commits each step.

## 1. Clean start and clean end
- Every match starts on an empty map (D: "make sure all powers on the ground get removed before the next match starts"). Started in `325fdc89`: bots' bodies and powers go before a match, and it waits for the first picks. **Finish it:** also clear at the **end** of a match (nothing burns or pops during the cutscene), people's powers when they go home or leave, timers and fuses in flight, smokes, walls, Rollers, anchors, darts, placed beacons, heal zones, shells, bullet holes and scorch marks, sounds still looping.
- Done when: every power that leaves something behind is used in the last seconds of a match by a player **and** a bot, and a scan of the world (server and client) at results, at the vote and at the next match's start finds none of it; same for a player who leaves with them out, and for a duel after it.

## 2. No test arena: the way in
- The Studio door goes (D): `ArenaTestService`, `ArenaTestController`, `StudioArenaToggle`, JOIN ARENA [F7], the `ArenaTest` gate in `MatchHost`. The arena runs in every public lobby server (not in hosted or match servers), behind one release flag in `Config/Release` so it can be switched off. Studio-only speed switches (`ArenaStageTime`, `ArenaFighters`, `ArenaNoIdle`, `ArenaMap`) may stay: they are no door and never work live.
- **PLAY (D):** the menu opens with a big JOIN at the top: mode and map picture, how many are playing, time left. Below it **DUELS**: the queues as they are. During a vote JOIN says JOIN NEXT and puts you in. A duel queue can run while you play the arena; when it pops the arena lets go of you (already coded in `MatchHost.joinArena`, never run: test it).
- Joining goes through a validated, rate-limited remote (security review), and through the portal's trigger (§8).
- Parties: joining takes the party's members in the lobby along (P); in team modes on one team where it fits.

## 3. Team deathmatch (D: release with it)
- Same match: six 60 s stages, powers on death, kill rules, vote, cutscene. Mostly free-for-all, sometimes teams: the vote's three cards are **mode + map**; one is TEAM DEATHMATCH on about one vote in three and never twice running (P), and the odds are config.
- Two teams of five, filled with bots, evened by each join; never moved mid-match unless a side is two short, and then the newest joiner on their next death (P). **Each team has its own side: its spawns are at one end, the other team's at the other** (the maps' own A / B ends). No friendly fire. If an enemy stands in your end you spawn at the free spot furthest from them.
- Most team kills when the time is up wins; a fall or a knife takes one off the team's count as it does off yours. A tie: the team that got there first.
- Screens: the top bar shows the two sides' totals with your side left (the duel bar's colours), the leaderboard two lists, the cutscene the winning team's top three, results TEAM WINS with your line. Names, outlines and powers read ally / enemy the way 2v2 does. Never a bot tell.
- During TDM, a subtle blue outline on visible allies replaces the cards over teammates (D, 2026-12-01). The teammate tag setting controls the outline.
- `Teams` already treats different ids as enemies: team mode is TeamIds shared by five.

## 4. Rewards
Paid at the end of a match, and on leaving for the time played (D in the plan). All numbers in `Config/Economy` / `Config/Progression`, one formula for both arena modes:

`share` = seconds played / match length; under 60 s pays nothing.

| | Free-for-all (P) | Team deathmatch (P) | Duels (D, second answer: not lowered; prices go up instead, §4b) |
|---|---|---|---|
| XP | 40 x share + 2 a kill (max 40) + place 1st 30, 2nd 20, 3rd 12, top half 6 | 40 x share + 2 a kill (max 40) + 24 for the win | as today: finish 20, win 30, round 4 (max 20), kill 2 (max 20) |
| Coins | 35 x share + 2 a kill (max 30) + place 45 / 30 / 18 / 8 | 35 x share + 2 a kill (max 30) + 32 for the win | as today: finish 20, win 60, round 5 (max 5), kill 2 (max 10) |
| Assist | 1 XP (inside the kill max) | same | none |

- Bots only: the scales as today (half XP, 0.75 coins). Daily coin cap stays 1,000; check it against two hours of arena and say if it should move.
- **Gun XP** per kill with the gun as in duels (`GunLevels.applyMatch`); rounds won become stages survived or it is kills only, whichever matches a duel's pace an hour (measure, write down both).
- **A win** for First Win, the win streak and badges: winning team in team mode; in free-for-all **first place only (D)**. Second and third still get their place pay.
- **First Win of the day (D):** one a day from duels **or** arena. Season pass rounds and the season's first win count arena matches too (by time played).
- **Streak (D):** one streak over duels and deathmatch. After at least half a match, finishing below first in free-for-all ends the streak even in a solo lobby. Streak wins, team deathmatch streak results and early-exit losses still require another real player.
- **Saving a streak costs more (D),** because deathmatch wins are harder: 100 → 150, doubling to 2,400 (P). With first place only, streaks are short: offer the save from a streak of 2, not 3 (P). Say so in the popup only as the price.
- Each payment has its own `PlayerDataService` transaction ID. The receipt settles the unpaid part of the match's cumulative coins and XP in the same write. Rejoining the same live match keeps its time and eliminations. Arena results show the full amount credited for the match and flag the daily coin cap. Falls and knife penalties still affect the scoreboard.
- Level rewards, pack gift and first-gun offer after the first match of **either** kind.

## 4b. Prices and daily rewards (owner, 2026-11-30, second answer)
- **Guns cost more (D):** "it should be a grind ... multiple sessions for people to unlock all guns". Rewards are not cut; prices go up. Anchor in hours, not in feeling: measure coins an hour from arena matches for a weak, a middle and a strong player (match pay, First Win, login, tasks, level rewards; daily cap on), then set prices so that (P)
  - the first gun (Prowler) stays the cheap one after match 1;
  - a sidearm is about one session (45 min), a middle primary 2 to 3, the top ones 6 to 9;
  - the whole set is weeks of play for a middle player, and nobody is stuck with the starters for long.

  Starting table (P; today's in brackets), moved to fit the measurement: Prowler 400 (400), Sheriff 1,000 (700), Shorty 1,100 (750), Hush 1,500 (1,000), Hornet 1,800 (1,200), Pump 2,000 (1,350), Lancer 2,700 (1,800), Marksman 4,200 (3,000), Scout 5,000 (3,500), Spirit 5,000 (3,500), Mauler 6,500 (4,500), Deadeye 9,000 (6,000): 40,200 (30,900). `Config/Loadout PRICES`. Owned guns stay owned. Check what the gun offer after match 1, the Robux coin packs and the bundles say or assume about prices. Also the gun-level coin buying (3 coins an XP): leave it unless it undercuts the grind.
- **Packs, charm boxes, cases stay (P):** Surge pack 900 coins, charm boxes 850, skin cases 1 / 3 / 6 / 8 Tickets, daily skins 1,000 / 2,500. Say in the report if the measured income makes one of them too cheap.
- **Daily rewards (D):** never a case; a power pack and a charm box on the way; day 7 is Tickets, and few of them (Tickets are precious: a Standard case is 1). `Config/Economy LOGIN`, today → then (P):

  | Day | Now | Then |
  |---|---|---|
  | 1 | 250 coins | 250 coins |
  | 2 | 1 Ticket | 1 Ticket |
  | 3 | 500 coins | 500 coins |
  | 4 | 2 Tickets | Strike Box (charm) |
  | 5 | 750 coins | 750 coins |
  | 6 | 3 Tickets | Surge Pack (power) |
  | 7 | 1,000 coins + Standard case | 2 Tickets + 500 coins |

  That is 3 Tickets a week (6 and a case now). Nothing Robux can buy may sit in it: check that packs and boxes are coins only (they are today), and the paid-random-item rules in countries where they matter. The Shop's row, the claim popup and the login toast show the pack and box art; a full stack pays the coin price instead. A save in the middle of its week keeps its day.
- **Never a case as a gift (D, said of the daily rewards):** the group reward (500 coins + Standard case) and other free cases: list them in the report and ask, change nothing there.

## 5. Tasks
- The Path (6 sets x 3 parts x 3 tasks, `Config/Tasks`) turns towards the deathmatch (D), and keeps some duel tasks so duels are not forgotten: about two in three arena or either, one in three duels (P). Nothing that only a duel can give blocks the first set.
- New counters: arena matches finished, kills in one life, multi-kills (2, 3), top three, stages with a kill, powers picked to level 3, kills with a power out, leader taken down, team wins, kills on each map. Text short, icons from the set, targets reachable in one sitting early on.
- Saves in the middle of the old Path keep what they finished; a task that changed keeps its progress if its counter still exists, else it counts as done if it was (write the migration and test it on real old shapes).

## 6. Stats: funnels and Explore
All through `LobbyServer/Telemetry`, server only, live only, custom fields short and few (Explore filters by them).
- **Side** (`practice` / `straight`, §7) and **mode** (`ffa` / `tdm` / `duel`) on every event, from the moment they are known, for good.
- **Funnel `Arena_v1`** (per player, first time): joined server → put on a side → arena offered → in the arena → first pick → first fight → first kill → first death → respawned → first match end → voted → second match → third. Funnel `ArenaMatch_v1` (per match): in → 1 min → 3 min → end → voted → next match. `TeamMatch_v1` the same for teams.
- **Onboarding:** `OnboardingPractice_v1` and `OnboardingStraight_v1` up to the third match, and one shared funnel from "put on a side" so the two compare.
- **Explore events** with mode, map, side: ArenaMatchEnd (value: kills; fields place, stage joined), ArenaQuit (value: seconds; fields stage, alive or dead, place), PowerPicked, PowerUsed, OwedPicksLeft, SpawnDeath (under 3 s), Multi, KnifeKill, Fall, MapVote, MapPlayed, MatchMinutes, Reward (coins, XP), StreakSaved, DuelQueued (from lobby or arena), PlayMenu (what was pressed), PortalEntered.
- **Duels keep theirs** (maps, rounds, queue, MatchLeft): nothing existing is renamed; new Onboarding versions only where steps changed.
- Session minutes 3 / 5 / 10 / 20, D1 / D3 / D7 and sessions in the first week by side. A note in `05 Production` says what each event means and which Explore view or funnel answers which question, and when the A/B is read (plan §9: 300 a side and 7 days).

## 7. New players: both paths (D: build both)
- By UserId, half and half, kept in the save, the odds and an off switch in config; an admin can force either side on themselves. Only new saves are put on a side.
- **Practice:** today's practice lane, reworded for the arena, then straight into it.
- **Straight in:** the first thing they see is the arena (cover → first cards). **Plain: nothing is instructed (D, 2026-11-30, third answer)**, no cues, spotlight, arrows, bubbles, pulsing buttons or opened pages, in the fight or in the lobby; only what every player has (key hints on the HUD, red counts on buttons, the note that says what you got). Easy bots for the first match as on the other side, nobody sent to a menu. The cues the plan spoke of (§9) stay off behind a config switch.
- **The gifts are the same on both sides (D: "enough coins ... for them buying it on both sides ... don't change the coin thing"), only the guiding differs:**

  | When | Both sides | Practice side also |
  |---|---|---|
  | First match over (one they finished and played half of, or 3 minutes of play, whichever comes first) | a one-time **welcome bonus** that tops their coins up to the Prowler's price (a first arena match pays about 60 of its 400) | today's guided offer: the Locker pulses, opens on the Prowler, UNLOCK / KEEP HAVOC |
  | Second match over | the free Surge Pack in the Backpack | today's guide to open it |
  | After that | nothing more | the next gun as a goal, SHERIFF 180 / 1,000 (P) |

  The bonus and the pack are each paid once, in the match's own transaction; somebody who bought or was given the gun another way gets no bonus. No case and no skin.
- What is open when (Shop, Backpack, Pass, daily reward popup, party) is the same on both sides: Shop from the first visit (P), the daily reward popup not before the second match is over (P).
- **Short (D: "I don't want to take up too much time"):** each guide one step, skippable, gone for good after one use. The vote is 12 s: for a practice-side player's first two votes their seat is held while a guide or its page is open, and they go in when they close it, also into a match that has begun.
- Beginner 2v2 leaves the first session on both.
- **Comparable numbers:** both sides send the same events at the same moments whether or not a guide was up: bonus paid, Locker opened, gun page seen, gun bought (which), gun equipped, pack got, Backpack opened, pack opened, power from it picked, and the next match started after each, with the seconds in between. Guide steps (shown, followed, skipped) are extra events on the practice side only and stand in no funnel the two share. What this test can say is which whole path is better, not whether the training or the guiding made the difference; say so where it is read.
- Must survive leaving in the middle, a phone, a full arena (they get a seat: a bot goes), and an arena between two matches (the vote is up: they go into the next one behind a cover, with something to do).

## 8. The portal (Portal session)
- **Where the Duels pads stand today a portal goes (D, plan §2); walking in joins.** The owner wants it to look **really cool: a hero piece with very good effects** (D). He has Blender open.
- Order: look at the Style Bible, the lobby's art direction and the place it stands in → **two or three concept directions for the owner to pick from** (ChatGPT prompt or a Blender block-out, whichever he likes) → hero model in Blender, hard surface, faceted, joins union before bevel → Studio with the lobby's pipeline → effects → captures from the spawn, up close, walking in, phone.
- Effects: the surface (layered, moving, deep, no flat neon disc), an idle that breathes, a reaction as you come near, a strong walk-in moment on your screen (fits the loading cover, under 0.6 s, no motion-sick camera), the state shown on it (playing, vote running, how many), sound. Game: stylised, clean, our own; no glow haze, no Glass near the camera, no SurfaceGui walls of text. Budget for phones, quality levels, reduced motion.
- The gate is tagged `ArenaPortal` (one invisible walk-in part) and shows state from attributes Build puts on it: `ArenaState` (`live` / `vote` / `load`), `ArenaMode`, `ArenaMapName`, `ArenaCount`, `ArenaEndsAt`. Portal owns `LobbyClient/Controllers/ArenaPortalFx`; Build owns the joining.
- The duel bays stay until the owner says what goes; propose where the portal can stand with them and without.

## 9. Maps
In the arena: **Big Arena, Dockyard, Canyon, Foundry.** Not built yet, for the owner to choose (D: don't build): **Old Town** (451 x 387, the best next one for 12 and more), **Wharf** and **Rooftops** (306 x 320 and 352; look at long sightlines; Rooftops has falls, which cost kills), **Metro**, **Greenhouse**, **Snowpeak** (long and thin: better for team deathmatch, where two ends are what is wanted). **Arena** and **Pier** are too small. New arena maps: concept first, after release.

## Rules for both
- `gauntlet-vault` first; house rules in `CLAUDE.md`. Commit small steps on `main`, exact paths only, never `git add -A`; other people's edits in the tree stay theirs. Don't push or publish. Never show who is a bot. `AuthorityMode` stays Automatic. Never stop a Play session or close a Studio you didn't start: check the Studio state first, and wait if the other session is testing.
- Each step: tested with two clients where people meet, phone / iPad / desktop captures for screens, duels and the practice lane still right, `stylua` and `selene` clean, the pure rules under `tools/checks`. A security review on every remote.
- Update the plan, Code Map, INDEX, Home (own lines) and a playtest note as steps land. The owner saves the place after Studio edits: say when.

## Build: as built (2026-12-01)
§1 to §7 are built and Studio-tested ([playtest](../05%20Production/Playtests/2026-12-01%20Arena%20Release%20Build.md)); not published. Numbers are in `Config/Arena`, `Config/Economy`, `Config/Progression`, `Config/Loadout`, `Config/Tasks`, `Config/Onboarding`. What was decided while building (P, the owner can change each):

- **Leaving takes your powers off every screen** (others' too), and a bot that comes back or gives up its seat likewise (before, the fire stayed on screen and burned nobody).
- **A duel search runs on in the arena**: start it in the lobby, join the arena, the bar shows it under the clock. When it finds one you leave the arena at once (MATCH FOUND and the trip are the lobby's). That never costs a streak. There is no button to start a search from inside the arena.
- **Only a party's leader takes the party along**; a member who walks in goes alone (being pulled out of the Shop by somebody else's step was worse).
- **4V4 and 5V5 (SOON) are off the PLAY menu** to make room; the four duel queues stand in one row under the arena.
- **The count on PLAY and the portal is everybody fighting**, bots too, and shows nothing during a vote or while nobody is in (both would tell).
- **Team match sides:** whoever joins goes to a party member's side where it fits, else to the side with fewer people, else the losing one. Bots even the numbers, so a side is never short of fighters; "two short" counts people.
- **The team card** has a chance of 0.5 in a vote after one without it, which comes to one vote in three (simulated: 33%).
- **The streak with one other person** counts the same person at most three times a day, as duels do; with more people in it there is no such cap.
- **Gun XP is kills only:** about 85 a match for the main gun, 757 an hour; a duel gives about 107, 860 an hour (kills, rounds, wins). Adding stages survived would have passed duels by half.
- **The pass counts arena time as it is:** a full match is 6 of a tier's 10 minutes, so about 5 tiers an hour of arena. Duels give about half that. If the pass runs out too fast, scale it (`SeasonPass`).
- **A match played** (matches, the first-match bonus, the pack, FINISH N MATCHES) is one finished with half of it played, or three minutes in it. Pay starts at one minute, as written. A late joiner's place and team win pay in full; a win for the streak and First Win needs half the match.
- **The welcome bonus** tops coins up to the cheapest gun (400), once, after the first match of either kind, for whoever has only the starter guns. **New saves start with 500 coins, so today it pays nothing** unless they spent some; **the 500 stay** (2026-12-01, the owner left it to Claude): the bonus is the safety net for whoever spent them.
- **The guided gun offer stays until match 4** (2 before: the next arena match follows at once).
- **The goal after the second match** is the callout over the Locker button (SHERIFF 180 / 1,000), practice side only, until match 10.
- **A held seat:** a practice-side player's first two votes, while any menu is open, 90 s at most.
- **Taken out by a duel** past half the match is no loss, but leaving the game before that duel's trip is (else a lost match could be dodged through the queue).
- **A party's leader can't pull somebody back** for a minute after they said SIT OUT, left, or were taken along.
- **A closing server pays everybody** what they have played, and no streak is lost.

### Income and prices (model, from Studio fights)
A match is 360 s and about 397 s to the next one: 8.9 an hour. Bots' fights: 12 to 15 kills a fighter in six minutes.

| Coins | Weak (6 kills) | Middle (13) | Strong (22) |
|---|---|---|---|
| a match | 47 | 72 | 100 |
| an hour of matches | 420 | 640 | 890 |
| a 45 min session, with First Win, login (286 a day on average) and level rewards | about 760 | about 1,050 | about 1,300 |

- **The price table fits as proposed:** sidearm 1,000 to 1,500 = one session; Hornet to Lancer 1,800 to 2,700 = 1.7 to 2.6; Marksman 4,200 = 4; Scout, Spirit 5,000 = 5; Mauler 6,500 = 6; Deadeye 9,000 = 8.6. The whole set (40,200) is 38 middle sessions, about 25 with the task Path's 16,375 coins.
- **The daily cap of 1,000 stays:** a middle player meets it after 1.6 hours of arena, a strong one after 1.1; two hours of arena would be 1,280 and 1,780. Raise it to 1,500 only if long sessions should pay more than login and tasks do.
- **Not too cheap at that income:** Surge pack 900 (about one session), charm box 850, daily skins 1,000 / 2,500. **Duels** pay about 580 an hour, so the arena is slightly better paid.
- **Free cases that are left (nothing changed, the owner decides):** the group reward (500 coins + Standard case). Season pass tiers have cases and goodie bags of their own. Coin packs 4 to 6 and the Starter Bundle add a case where paid random items are allowed.
