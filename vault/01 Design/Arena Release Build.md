# Arena release build (brief, 2026-11-30)

The owner's answers after playing the arena, as one build list. **Work from this note**, not from the chat. (D) = the owner decided, (P) = Claude's proposal, use it unless he says otherwise. The mode itself: [Arena Mode Plan](Arena%20Mode%20Plan.md) (§3, §18 as built). Tests so far: [Arena First Playable](../05%20Production/Playtests/2026-11-30%20Arena%20First%20Playable.md).

**Goal (D):** the deathmatch becomes the main game; duels stay, smaller. Release with free-for-all **and** team deathmatch. Real phones and a live server: the owner, later.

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
- `Teams` already treats different ids as enemies: team mode is TeamIds shared by five.

## 4. Rewards
Paid at the end of a match, and on leaving for the time played (D in the plan). All numbers in `Config/Economy` / `Config/Progression`, one formula for both arena modes:

`share` = seconds played / match length; under 60 s pays nothing.

| | Free-for-all (P) | Team deathmatch (P) | Duels now → then (P; D: lower them) |
|---|---|---|---|
| XP | 40 x share + 2 a kill (max 40) + place 1st 30, 2nd 20, 3rd 12, top half 6 | 40 x share + 2 a kill (max 40) + 24 for the win | finish 20 → 15, win 30 → 22, round 4 → 3 (max 15), kill 2 (max 14) |
| Coins | 35 x share + 2 a kill (max 30) + place 45 / 30 / 18 / 8 | 35 x share + 2 a kill (max 30) + 32 for the win | finish 20 → 15, win 60 → 42, round 5 → 4, kill 2 (max 8) |
| Assist | 1 XP (inside the kill max) | same | none |

- Bots only: the scales as today (half XP, 0.75 coins). Daily coin cap stays 1,000; check it against two hours of arena and say if it should move.
- **Gun XP** per kill with the gun as in duels (`GunLevels.applyMatch`); rounds won become stages survived or it is kills only, whichever matches a duel's pace an hour (measure, write down both).
- **A win** for First Win, the win streak and badges: winning team in team mode; in free-for-all **top three (P; the owner is asked: or first place only)**.
- **First Win of the day (D):** one a day from duels **or** arena. Season pass rounds and the season's first win count arena matches too (by time played).
- **Streak (D):** one streak over duels and deathmatch, they stack. In the arena only a match you finished and played at least half of counts; leaving after half of it is a loss, before that nothing (P); a match needs one other real person in it, as duels do.
- **Saving a streak costs more (D),** because deathmatch wins are harder: 100 → 150, doubling to 2,400 (P). Say so in the popup only as the price.
- Every payment: one `PlayerDataService` transaction with its own id (no double pay on leave and rejoin), server numbers only. The end screen shows what you got (coins, XP bar, gun levels) over the vote in the lobby or the results: short, never in the way of the vote.
- Level rewards, pack gift and first-gun offer after the first match of **either** kind.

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
- **Straight in:** the first thing they see is the arena (cover → first cards), with the practice's cues on the real fight (move, shoot, use your power, you get a power when you respawn), each gone once done, easy bots for the first match, nobody sent to a menu.
- Beginner 2v2 leaves the first session on both. Offers and the pack after the first match, Shop open from the first visit (plan §9).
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
