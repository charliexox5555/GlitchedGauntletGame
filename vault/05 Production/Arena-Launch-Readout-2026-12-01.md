# Draft Duels Deathmatch launch readout, December 1, 2026

Keep testing Deathmatch. Straight-in gets players fighting quickly. The opening session loses players during Deathmatch and again before the next match. The old duel flow recorded substantially more first matches finished and second matches started. Day 1 retention and first-day playtime for the Deathmatch cohort are still needed for the decision.

## Scope

Creator Dashboard Funnels used Last 1 day and showed a Dec 1, 6:00 AM refresh. The last-hour slice of FirstArena had 205 assignments, 167 first fights, 32 qualifying ends and 14 second starts, consistent with the broader early pattern. Activity History showed Dec 1 publishes at 1:35, 2:21, 3:25 and 7:56 AM Central. The overview showed V1642 live. The funnel reporting cutoff predates the 7:56 AM publish. Arena-specific funnels are the cleanest directional read of the launch. Legacy funnels and experience-wide cards mix earlier sessions and versions. The Explore table labeled the displayed custom-event bucket Nov 30. Compare event counts within that bucket and keep them separate from funnel counts.

[Funnels](https://create.roblox.com/dashboard/creations/experiences/10772880160/analytics/funnels) · [Explore](https://create.roblox.com/dashboard/creations/experiences/10772880160/analytics/explore) · [Activity History](https://create.roblox.com/dashboard/creations/experiences/10772880160/activity-history) · [Error report](https://create.roblox.com/dashboard/creations/experiences/10772880160/analytics/errors) · [Retention](https://create.roblox.com/dashboard/creations/experiences/10772880160/analytics/retention) · [Roblox funnel counting](https://create.roblox.com/docs/production/analytics/funnel-events) · [Roblox custom events](https://create.roblox.com/docs/production/analytics/custom-events)

## First session and A/B

FirstArena_v2, by user. The path columns use Custom Field 3 on the same funnel. Percentages are from assignment.

| Milestone | All | Practice | Straight-in |
|---|---:|---:|---:|
| Assigned | 390 | 186 | 204 |
| Arena entered | 336 (86.2%) | 136 (73.1%) | 200 (98.0%) |
| First pick credited | 332 (85.1%) | 135 (72.6%) | 197 (96.6%) |
| First fight | 316 (81.0%) | 124 (66.7%) | 192 (94.1%) |
| Qualifying first end | 62 (15.9%) | 28 (15.1%) | 34 (16.7%) |
| Second match | 36 (9.2%) | 14 (7.5%) | 22 (10.8%) |
| Third match | 3 (0.8%) | 1 (0.5%) | 2 (1.0%) |

Only 62 of 316 first fighters recorded a qualifying end. The practice group that made it into combat finished at 28/124 (22.6%), versus 34/192 (17.7%) straight-in. Players who complete practice are a selected group. Read the experiment from assignment. The practice-specific funnel counted 40 lost between Frost and practice end (181 to 141). The two side-specific funnels showed 126/192 (65.6%) and 196/205 (95.6%) at first fight and 14/192 and 22/205 at second match. Use FirstArena_v2 for the direct A/B.

Explore confirmed the first-fight gap independently, with 113 first fights from 174 practice assignments and 184 from 195 straight-in. The average time since joining among players who fought was 101.27s with practice and 18.24s straight-in. Actual first kills were 93 and 142, qualifying ends 26 and 32, and second-match starts 13 and 21. The apparent practice advantage in average SessionMinutes event value is a property of the 3/5/10/20-minute threshold events. Use unique users at each threshold per assignee or measured first-day minutes.

## Deathmatch sessions and exits

A session in these two funnels is one player's participation in one match. The End step includes late joiners at the final result. FirstArena qualifying ends require at least 180 live seconds in the current six-minute format. The 60-second minimum gates XP and coin payouts. Roblox fills skipped steps, so an End or Next match can credit a minute or vote that never happened. See [ArenaPay](../../src/shared/ArenaPay.luau) and [ArenaStats](../../src/server/Services/ArenaStats.luau).

| Mode | Entered | 1 minute credited | 3 minutes credited | End | Vote credited | Next match |
|---|---:|---:|---:|---:|---:|---:|
| Free-for-all | 366 | 268 (73.2%) | 155 (42.3%) | 126 (34.4%) | 87 | 78 (21.3%) |
| Team Deathmatch | 63 | 52 (82.5%) | 34 (54.0%) | 24 (38.1%) | 9 | 9 (14.3%) |

- Free-for-all lost 98 of 366 before the one-minute step and another 113 between minute one and three. TDM held up better through three minutes, then only 9 of 24 finishers entered the next match versus 78 of 126 in FFA. TDM is a small sample and the next match can rotate modes.
- Explore showed 301 quit events. Of those, 227 were game exits (the code's `server` label), 47 left for the lobby, 22 were idle and 5 went to duels. Stages 1–6 recorded 51, 52, 42, 41, 47 and 68 quits. Stage counts lack the number exposed and exits can repeat across matches.
- MatchMinutes averaged 1.17 minutes for bot-only segments and 1.96 with another human. Server population and who stays can affect both. Compare under similar join times before attributing the difference to bots.
- The 160 ArenaMatchEnd events include 43 lower-half finishes for players who entered at stage six. Those players had at most about one minute before results. Count seen-results and qualifying progression separately when comparing first matches.
- Frost, Molly and Dash led power picks with 568, 351 and 259. OwedPicksLeft averaged 1.38 on practice and 2.18 on straight-in among recorded match ends in Explore. This supports checking the visibility and timing of power selection. Five SpawnDeath events and the available map vote totals lack enough exposure data to rank spawn safety or maps. Map vote counts were highest for FFA Foundry4 (32) with different ballot exposure.
- V1640 recorded client `[Health] C backdrop timeout … Vote` warnings at about 10.4–10.5 seconds. The code sets a 12s results window and a 12s vote window before reveal/load. Reproduce the results-to-vote transition on a physical phone and desktop, and record results visible, next-match intent and first controllable spawn.

## Other funnels and earlier baseline

| Funnel | Snapshot |
|---|---|
| Arena_v1 | 416 joined, 357 offered, 348 entered, 330 credited first fight, 309 credited kill, 276 credited respawn, 99 qualifying ends, 41 second matches and 7 thirds. Use actual AR events for pick, kill, death and vote. |
| Matchmaking | 1,281 searches, 967 found (75.5%), 955 teleport requested (74.6%). |
| Match and MapFlow | 1,020 duel sessions ready, 998 first rounds live, 767 match saves. MapFlow recorded 768 completions from 1,018 loads (75.4%). These mix versions and earlier traffic. |
| Onboarding_v4 | 1,083 past loading, 872 ready to fire, 716 practice finished, 499 first rounds live, 371 first saves, 224 second fights, 170 second saves, 105 third fights. Mixed path and release window. |
| Onboarding, v2, v3 | 590, 586 and 608 entrants in Last 1 day. End conversions 21.0%, 14.3% and 13.7% on differently defined funnels. Historical and mixed-server context. |
| OnboardingCase and Case Opening | 2 of 64 equipped after the legacy case-opening step. 67 of 67 eligible case opens saved in the transaction funnel. |
| SeasonPass_S1 | 18 of 94 tier-one players claimed the reward (19.1%). |

Explore recorded 158 DuelQueued events, including 2 from inside Arena, and 11 recorded PortalEntered events. These are counts of actions and cannot establish the proportion of players who saw the portal or adopted duels.

The Nov 29 review recorded 2,257/2,408 (93.7%) reaching a first live duel, 1,606/2,408 (66.7%) finishing and 1,076/2,408 (44.7%) reaching a second. The Deathmatch first-fight rate on straight-in is close. Its qualifying ends and repeat starts are far below that benchmark. The overnight launch cohort has a different opportunity to finish and the comparison lacks a traffic-source match. The Nov 30 loading readout also documented a pre-fight blocker on the old practice route. [Nov 29 growth review](Draft%20Duels%20Growth%20Review%202026-11-29.md) · [Nov 30 loading readout](Playtests/2026-11-30%20Loading%20and%20Funnel.md)

The dashboard's latest mature high-volume cohorts showed D1 of 5.64% on Nov 28 (1,207 entrants) and 3.70% on Nov 29 (2,212). Overview showed 5.8 minutes average playtime and 4.26% D1 on seven-day cards. These are baselines. No matured Deathmatch cohort was displayed. Seven-day Home showed about 2,448 daily unique viewers and 27 daily players, with 1.07% play-through on the Home Recommendations page. This and the 10 concurrent players in the morning snapshot do not establish a post-launch trend.

## Follow-up

1. Verify the results, vote and next-fight path on the current build. Track the time from results visible to playable spawn and preserve a seat without requiring a map selection. Prioritize a confirmed cover or loading failure.
2. Once the opening paths have their minimum sample, test a three-to-four-minute opening match or a first meaningful reward in the first minute. Give a player who lands in the last stage an immediate objective, a clear countdown and a path into a fresh match. Measure same-denominator first kill, two-minute activity, progression earned and actual second spawn so changed match length does not manufacture a completion gain.
3. Keep the initial two paths stable while gathering the planned 300 per side and seven days. Compare first-day minutes and D1 by entry path, device, acquisition source and place version. Verify the final dashboard range includes the current version. Scale paid traffic only after the opening-session metrics improve and D1 begins clearing the old 3.7–5.6% range. The existing design target is 7%.

## Afternoon follow-up

Creator Dashboard Funnels, Last 1 day, refreshed at 1:00 p.m. Central. The experience was checked at about 3 p.m. V1642 was live. These are overlapping snapshots. The Last 1 day view includes older servers in the legacy funnels. Latest-hour FirstArena_v2 had 224 assignments, 187 first fights, 32 qualifying ends, 19 second matches and six thirds. The one-hour view is especially sensitive to the time required to play through later matches.

| FirstArena_v2 | Morning | Afternoon | Afternoon practice | Afternoon straight-in |
|---|---:|---:|---:|---:|
| Assigned | 390 | 1,195 | 573 | 622 |
| Entered | 336 (86.2%) | 1,044 (87.4%) | 435 (75.9%) | 609 (97.9%) |
| First fight | 316 (81.0%) | 995 (83.3%) | 402 (70.2%) | 593 (95.3%) |
| Qualifying first end | 62 (15.9%) | 192 (16.1%) | 82 (14.3%) | 110 (17.7%) |
| Second match | 36 (9.2%) | 115 (9.6%) | 45 (7.9%) | 70 (11.3%) |
| Third match | 3 (0.8%) | 21 (1.8%) | 6 (1.0%) | 15 (2.4%) |

The first-fight-to-qualifying-end rate was 19.6% in the morning and 19.3% in the afternoon. First-end-to-second was 58.1% and 59.9%. The separate practice funnel lost 104 of 549 between Frost and practice completion (18.9%). Straight-in reached fighting in 17.63s on average and practice in 96.32s among players who fought in the Explore read.

| Session funnel | Entered | 1 minute credited | 3 minutes credited | End | Vote credited | Next match |
|---|---:|---:|---:|---:|---:|---:|
| FFA | 1,191 | 877 (73.6%) | 524 (44.0%) | 440 (36.9%) | 290 | 253 (21.2%) |
| TDM | 130 | 98 (75.4%) | 62 (47.7%) | 47 (36.2%) | 18 | 17 (13.1%) |

FFA lost 314 before the minute-one step and 353 between one and three. FFA's entry-to-next rate was 21.3% in the morning and 21.2% in the afternoon. TDM's initial advantage at three minutes narrowed from 11.6 points to 3.7. Its end-to-next rate was 17/47 (36.2%) versus 253/440 (57.5%) in FFA. Next-match participation can cross modes.

### Explore and context

- In the independent Explore window, practice and straight-in recorded 536 and 588 unique assignments, 376 and 568 first fights, 308 and 442 first kills, 74 and 101 qualifying ends, and 37 and 62 second spawns. At least three visit minutes were recorded for 232 and 185 users, five minutes for 114 and 113, and ten minutes for 34 and 39. Threshold events can include return visits. Practice raises early time spent with its longer intro, with near-equal numbers by five and ten minutes. Compare actual combat minutes and D1 before picking an experiment winner.
- MatchMinutes averaged 2.05 with another human and 1.58 with only bots. ArenaQuit had 891 events, including 689 game exits, 135 exits to the lobby, 58 idle removals and nine duel transfers. There were 535 alive and 356 dead at the exit. These are events and the stage counts lack exposure denominators.
- ArenaMatchEnd recorded 115 lower-half finish events for people who joined in stage six. They could see results after a very short stint, without hitting the 180 seconds required for a qualifying end in a six-minute match. ArenaStats also keys its new-player second and third markers off saved match count. Count actual consecutive playable spawns separately from progression eligibility.
- DuelQueued had 443 events, four from inside the Arena. PortalEntered had 34 events. SpawnDeath recorded 16 occurrences, with total death exposure missing. Average unused picks at results were 1.62 straight-in versus 1.30 practice.
- The old duel clock was round-based with a 50s round timer and up to nine rounds in a first-to-five match. Quick eliminations could end rounds much sooner. The matched wall-clock distribution is unavailable. Deathmatch is fixed at 360 seconds, with clear result gates farther apart than the duel's intermediate round outcomes. Two full Arena matches are 12 combat minutes plus transition time. Most of the observed FFA loss occurs before three minutes, so shortening the end timer alone may miss the problem.
- The seven-day Overview showed 5.7 minutes average playtime, 4.01% D1 and 0.97% play-through. These are mixed cohorts. At 3:05 p.m. the real-time cards showed eight concurrent users, 5.9-minute session time by place, 59 FPS, and 0.00% crash rate on the card. In the V1642-filtered Last 1 day Performance view the half-hourly average session time was 3.0 minutes, displayed crash rate 0.13%, and P10 frame rate card 54. Seven-day acquisition included 5,845 of 6,380 total new players from Sponsored Ads and 186 from Home. Last high-volume mature D1 remained Nov 29 at 3.70% (2,212) and Nov 28 at 5.64% (1,207).

| Other dashboard funnel | Afternoon result |
|---|---|
| Arena_v1 | 1,253 server joins, 1,088 Arena offers, 1,069 entries, 1,027 first fights, 302 qualifying ends and 29 thirds. |
| Matchmaking | 1,146 search sessions, about 79.3% reached teleport requested. |
| Match and MapFlow | 960 duel sessions, about 75.3% saved. MapFlow had 724 completions on 955 sessions (75.8%). |
| Onboarding_v4 | 1,576 saves ready, 1,187 ready to fire, 1,002 practice completions, 686 first moves after the lobby, 568 credited first rounds, 462 first saves, 251 second fights and 103 third fights. Steps can be credited when another route skips them. |
| Onboarding, v2 and v3 | 306, 305 and 321 entrants, with 27.1%, 19.0% and 18.1% final conversions on differently defined, historical tracks. |
| OnboardingCase, Case Opening, SeasonPass_S1 | One of 36 legacy case openers equipped the skin. 38 of 38 eligible openings saved. Nine of 66 tier-one players claimed the pass reward. |

### Live defects on V1642

The error report filtered to V1642 and New errors since V1642 showed 188 occurrences across 175 message rows. Counts are logs and can repeat for the same player. They cover more than one mode. V1642 also showed high-volume messages first seen in older builds, including 961 Player:Move calls without a character, 512 dropped remote-event invocations, and 61 animation-track-limit warnings in the sampled report.

| V1642 symptom | Occurrences | Triage |
|---|---:|---|
| Empty hands, arming again | 83 | First priority. The client recovered or retried missing loadout or viewmodel state during Live. Track spawn-to-first-usable-shot and recovery success by mode and device. Times in the HealthLog message are session age. |
| No cards yet, asking | 29 | Client requested the draft again. Record offer delivery and successful card interaction on the same spawn. |
| Fighter not here yet, covering | 11 | Client re-covered an incomplete spawn. Correlate body, loadout and draft ordering before attributing it to network or content. |
| Backdrop timeout | 12 | Seven Vote, three Draft, one Intermission, one Live. The watchdog drops the cover after a timeout. Reproduce on a phone and on a slow join. |
| Body off spawn and server rebuilt body | 6 and 2 | Inspect body replacement and readiness order. The body-off-spawn warning is from the duel MatchService. |
| Bot stuck | 24 | Reproduced Dockyard Roam stalls in the local single-player test. Prioritize time to first opponent contact on bot-heavy servers. |
| Weapon damage guard got a Model where UserId was expected | 11 | The guard is caught and the ordinary damage pipeline continues. A protection may be skipped for affected hits. Instrument the callback identity before assigning the fault. |
| Practice body never ready and lesson not visible | 5 and 1 | Trace practice body setup separately on slow clients. |

### Next decisions

1. Treat the weapon card and body recovery as release bugs. Build a per-spawn trace of playable body, equipped weapon, draft usable and first accepted shot. Trace result shown, vote shown, retained seat and next playable spawn in the same visit.
2. Open Backpack, Party and Pass from the first controllable lobby visit. Locker and Shop already open. Keep ownership, purchase checks, the earned SURGE pack and when it is granted. Use a badge when the pack arrives. A useful empty Backpack state can point to the next reward. Opening Party early helps players arriving with a friend, especially at the measured concurrency.
3. Test one pick on entry, a small first-combat goal and visible progress within 60–90 seconds. Put catch-up picks on later respawns and clearly label the power slot separately from selection keys. For stage-six joins, say the match is already in progress and carry the player's choice into the next fight. Keep the six-minute server clock for a first-payoff experiment to isolate the change.
4. Test a faster rollover separately. Keep the seat by default, combine the results and optional vote where feasible, and stream the next map during results. Compare the time to a usable weapon and actual next spawn. If a shorter first match is tested, compare 60/120-second activity and the next playable spawn per assignment at a fixed time horizon.
5. The sample exceeds 300 per path. Compare matured D1 and first-day combat minutes after the planned observation period. Keep the build and source mix identified, monitor loss before three minutes, and keep paid traffic at a test scale until the experience produces stronger second fights and returns. See [the arena mode plan](../01%20Design/Arena%20Mode%20Plan.md) and [Retention Cohorts](../LihFolk/52%20Core%20Concepts/Retention%20Cohorts.md).

### Spawn warning source trace

- `ArenaMatch_v1` and `MatchMinutes` time the Arena seat during a live match. An in-progress join starts the timer before the entry draft and before the body spawns. Time after a death also counts while the player holds their seat. This makes the current 1m/3m events participation measures. A first usable shot and time spent armed would measure actual combat readiness. [ArenaService](../../src/server/Services/ArenaService.luau)
- The empty-hands watchdog runs after 0.8 seconds of its unarmed condition. It checks the match phase and the current humanoid, without requiring the Arena spawn or draft to have cleared. The log covers both missing loadout state and missing viewmodel. Arena has an explicit loadout send at spawn, the global CharacterAdded handler can also give the loadout, and the client asks again when its body arrives. Reproduce this ordering on a slow entry and a slow respawn. Use the current body or life to correlate the server send, client equip and first accepted shot. [WeaponController](../../src/client/Controllers/WeaponController.luau) · [WeaponService](../../src/server/Services/WeaponService.luau)
- The draft warning begins after a half-second with an advertised pick and no offer ID seen. It asks the server to sync the existing offer, so count the offer arriving and the player being able to lock it in before judging the severity. HealthLog's timestamp is time since the player joined. The reviewed source establishes these warning triggers and leaves the cause of the published V1642 incidents open. [DraftController](../../src/client/Controllers/DraftController.luau) · [HealthLog](../../src/shared/HealthLog.luau)

## Evening launch audit

Creator Dashboard checked on December 1 around 8:45 p.m. Central. Funnels last refreshed at 7:00 p.m. The published place history maps the 1:35, 2:21, 3:25 and 7:56 a.m. activity entries to V1631, V1637, V1640 and V1642. Activity History records restarts at 3:26 and 7:56 a.m. Version History shows the save times, including 7:38 a.m. for V1642. Later place saves were unpublished. Rojo was serving `default.project.json` on `127.0.0.1:34873`, and Studio had the correct place open in Edit. The live Server Browser showed four V1642 instances in one snapshot, one public and three reserved. [Activity History](https://create.roblox.com/dashboard/creations/experiences/10772880160/activity-history) · [Published place history](https://create.roblox.com/dashboard/creations/experiences/10772880160/places/71551303511506/version-history) · [Live servers](https://create.roblox.com/dashboard/creations/experiences/10772880160/server-management/71551303511506/servers)

### A/B decision

The split is assigned in game code and saved for new players. Creator Dashboard Experiments was empty. The primary comparison uses `FirstArena_v2`, by user, with Custom Field 3 set to the path. Percentages use every assignment for that path. These are the latest seven-day dashboard totals for the new funnel and contain multiple live launch builds.

| Milestone | Practice | Straight into Arena |
|---|---:|---:|
| Assigned | 883 | 945 |
| Entered | 665 (75.31%) | 925 (97.88%) |
| First fight | 621 (70.33%) | 902 (95.45%) |
| Qualifying first finish | 117 (13.25%) | 148 (15.66%) |
| Second match | 63 (7.13%) | 86 (9.10%) |
| Third match | 10 (1.13%) | 17 (1.80%) |

Straight-in gains 25.12 percentage points at first fight and 1.97 points at second match. An approximate unadjusted 95% interval for the second-match difference is −0.53 to +4.46 points. Among first fighters, 117/621 practice players and 148/902 straight-in players recorded a qualifying end. Players who got through practice are a selected group. The afternoon Explore read found a first fight in about 18 seconds straight-in and 96 seconds after practice among players who fought. The evening practice-specific funnel lost 163 of 843 between slowing the rival with Frost and completing practice. The same-funnel totals above supersede the earlier comparison for the evening snapshot. [Practice cohort](https://create.roblox.com/dashboard/creations/experiences/10772880160/analytics/funnels?tab=FirstArena_v2&filter_CustomField3=practice) · [Straight-in cohort](https://create.roblox.com/dashboard/creations/experiences/10772880160/analytics/funnels?tab=FirstArena_v2&filter_CustomField3=straight)

Keep both paths through the planned seven days. The sample passed 300 per side and D1 and first-day playtime are still needed. Explore showed sparse `Return` data. For planning, detecting a D1 move from 4% to 6% at 80% power and a two-sided 5% threshold takes about 1,861 mature players per path. Read at seven days and allow more time if the interval still spans the smallest worthwhile lift. Keep assignment stable across shared bug fixes and tag version, platform and acquisition source. Straight-in is the candidate to make the default if first-day playtime and D1 hold up. Make practice replayable or test one short in-match cue after this comparison. [Arena Mode Plan](../01%20Design/Arena%20Mode%20Plan.md#9-new-players) · [Return event](https://create.roblox.com/dashboard/creations/experiences/10772880160/analytics/explore?metric=CustomEventsV2&filter_CustomEventName=Return&filter_AggregationType=CountUser&breakdown=CustomField3&breakdown=CustomField1&chartType=spline&rangeType=Last7Days&granularity=Daily)

### Arena and duel funnels

| Funnel | Entered | 1 minute credited | 3 minutes credited | End | Next match |
|---|---:|---:|---:|---:|---:|
| FFA, by session | 1,826 | 1,327 (72.67%) | 804 (44.03%) | 657 (35.98%) | 359 (19.66%) |
| TDM, by session | 176 | 133 (75.57%) | 79 (44.89%) | 62 (35.23%) | 23 (13.07%) |

FFA loses 499 sessions before one minute and 523 more before three minutes. After an end, 359/657 FFA sessions and 23/62 TDM sessions recorded a next match. Next matches can cross modes, TDM has a smaller sample, and Roblox fills skipped funnel steps. The minute counters track time holding an Arena seat during a live match, including draft and respawn. A qualifying first end is different from simply seeing results after joining late. Track the raw events for results shown, first usable shot, retained seat, and second controllable spawn. [FFA funnel](https://create.roblox.com/dashboard/creations/experiences/10772880160/analytics/funnels?tab=ArenaMatch_v1) · [TDM funnel](https://create.roblox.com/dashboard/creations/experiences/10772880160/analytics/funnels?tab=TeamMatch_v1) · [Roblox funnel counting](https://create.roblox.com/docs/production/analytics/funnel-events)

`Arena_v1` recorded 1,910 joins, 1,625 entries, 1,563 first fights, 433 qualifying ends, 160 seconds and 40 thirds. Older `Onboarding_v3` recorded 2,962 first saves, 2,014 second matches, and 1,131 thirds from 4,795 saves ready. Mixed-period `Onboarding_v4` recorded 808 first saves, 472 second matches and 216 thirds from 2,890 saves ready, with large step drops at ready-to-fire and the first lobby move after practice. `Matchmaking` recorded 7,967 searches with 77.26% reaching teleport requested. The next checkpoint should be reserved server arrival, `MatchReady`, and first controllable round. `Match` recorded 75.68% saved on 11,136 sessions, and `MapFlow` recorded 75.98% completed on 11,115 loads. Historical duel funnels have different eligibility, traffic and clocks. They justify keeping duels easy to find and measuring them on the same outcome definitions. [Funnels](https://create.roblox.com/dashboard/creations/experiences/10772880160/analytics/funnels)

### Performance and errors

These are medians of the exported half-hour dashboard points, using Central Time. There are eight points from 3:30 to 7:30 a.m. exclusive and 24 from 8 a.m. to 8 p.m. exclusive. These are time-based slices with changing traffic, server types and platform counts. The dataset does not contain per-player denominators and cannot isolate the effect of the hotfix.

| Metric | Before restart | After restart |
|---|---:|---:|
| Server CPU time | 3.77 ms | 1.85 ms |
| Server CPU core utilization | 19% | 12% |
| Server heartbeat, P10 | 24.0 | 21.9 |
| Client FPS, P10 overall | 41.3 | 44.0 |
| Client FPS, P10 phone | 34.1 | 37.9 |
| Server memory | 278 MB | 287 MB |
| Session time by place, overall | 3.78 min | 3.25 min |
| Session time by place, phone | 3.67 min | 2.87 min |

The one-day Performance cards showed 0.15% client crash rate, phone out-of-memory exits, 1.24 GB client memory and 251 MB average server memory. The server crash view had no data in the window. All four Server Browser rows in one live snapshot showed 60 FPS, with 730–1,033 MB displayed per instance. Low-tail heartbeat drops still show up across half-hours, so profile by server role and population with a physical phone plus desktop. Memory Stores showed 0.03% average memory quota use and mostly successful operations. [Performance](https://create.roblox.com/dashboard/creations/experiences/10772880160/analytics/performance) · [Crashes](https://create.roblox.com/dashboard/creations/experiences/10772880160/analytics/crashes) · [Memory Stores](https://create.roblox.com/dashboard/creations/experiences/10772880160/analytics/memory-stores)

Error Report showed 10,787 entries overall in the last day, including 213 on V1637, 5,509 on V1640 and 5,011 on V1642. The windows differ in length and log counts can repeat per player. V1637 had 191 server animation load errors. V1640 had 2,577 movement-without-character warnings, 906 sound timeouts, 610 client animation-load errors and 320 dropped client remote events. V1642 still had 2,567 movement-without-character warnings, 848 dropped client remote events, 446 lobby movement corrections, 180 animation-load errors, 61 animation-track-limit warnings, and sound, mesh and PBR load failures. Read the dropped-remote signatures and identify the event before choosing a fix.

V1642 had 368 occurrences from signatures first seen on the build, across 324 displayed rows. They include 140 empty-hands recoveries, 56 draft re-fetches, 22 missing-fighter covers, 21 backdrop timeouts (9 Vote, 7 Draft, 3 Live, 2 Intermission), 16 sound HTTP 429s, 15 invalid `UserId` accesses on dummy models, nine off-spawn warnings, nine practice bodies that never became ready and seven client re-entrancy events across three signatures. The full version filter counted 21 dummy guard warnings and two server teleport HTTP failures, plus a client teleport-already-in-progress error. The new-signature view included one reserved-match cancellation waiting for `MatchReady`. The code catches the dummy guard error and continues damage. The two general UI callbacks named in the report are `TextFit` and `LockerV3Controller`. Instrument recovery success and affected sessions so logs can be turned into player-impact rates. [V1642 error report](https://create.roblox.com/dashboard/creations/experiences/10772880160/analytics/errors?filter_Place=71551303511506&filter_PlaceVersion=1642) · [New V1642 errors](https://create.roblox.com/dashboard/creations/experiences/10772880160/analytics/errors?filter_Place=71551303511506&filter_PlaceVersion=1642&filter_FirstSeenPlaceVersion=1642&rangeType=Last1Day)

### Retention, acquisition, and monetization

- Seven-day Overview was 5.7 minutes average daily playtime, 4.01% D1 and 0.97% play-through. Shooter medians shown were 13.0 minutes, 7.71% and 1.45%. Latest mature high-volume D1 cohorts were Nov 28 at 5.64% (1,207) and Nov 29 at 3.70% (2,212). The 28-day Engagement view shows 29.17% of new users still playing after five minutes, with 4.7-minute new-user sessions and 10.3-minute returning-user sessions. The old D7 and D30 aggregates had limited mature data and do not describe this release. [Overview](https://create.roblox.com/dashboard/creations/experiences/10772880160/overview) · [Retention](https://create.roblox.com/dashboard/creations/experiences/10772880160/analytics/retention) · [Engagement](https://create.roblox.com/dashboard/creations/experiences/10772880160/analytics/engagement)
- Acquisition reported 6,016 of 6,586 new plays from ads (91.3%), 272 Friends and 194 Home in the 56-day cumulative view. Ads D1 was 4.13% and Home was 3.65% for mature cohorts. Home play-through was 1.07% in its recommendation view, with 24.22% first-play bounce under 60 seconds and 25.26% at 61–180 seconds. The Dec 1 campaign was paused, with 47,639 impressions, 2,694 clicks, 5.7% CTR and 7.98 credits spent. One creative received 42,009 impressions and 2,521 clicks at 6.0% CTR. Its plays, cost per play and playtime remained blank, so click rates cannot establish first-fight or return quality. The public description still sells gun drafts each round and omits drop-in Deathmatch. Align the description and creative to spawning with your loadout, drafting powers and choosing Arena or Duels. Keep paid traffic at test scale and compare first fights, second spawns and D1 by source before scaling. Test short Spanish prompts after the English flow works (Spanish 25.7% of monthly users, English 42.9%). [Acquisition](https://create.roblox.com/dashboard/creations/experiences/10772880160/analytics/acquisition) · [Ads Manager](https://create.roblox.com/advertise/manage?universeId=10772880160) · [Public listing](https://www.roblox.com/games/71551303511506/DRAFT-DUELS)
- Monetization showed zero Robux spent and 0.00% conversion over 28 days. No sales appeared in Developer Products Analytics. The catalog had 23 developer products, including a 67-Robux starter bundle, a 99-Robux standard case and the 689-Robux Season 1 Premium product. The economy dashboard had no usable currency source or sink data. `SeasonPass_S1` counted 764 at tier one, 173 reward claims and 18 premium prompts. `OnboardingCase` recorded 437 opens with 154 skins equipped. `Case opening` saved 474 of 475 eligible opens. Add or validate offer viewed, inspected, prompt shown, receipt granted and item equipped events. Test a visible, guaranteed cosmetic after an earned moment and a one-tap equip on the free reward. Verify the product prompt and receipt grant on the release build before judging price or paying for more traffic. [Monetization](https://create.roblox.com/dashboard/creations/experiences/10772880160/monetization/overview) · [Developer products](https://create.roblox.com/dashboard/creations/experiences/10772880160/monetization/developer-products) · [Economy](https://create.roblox.com/dashboard/creations/experiences/10772880160/analytics/economy)

### Order of work

1. Reproduce spawn, draft and rollover readiness on a physical phone and desktop, including an Arena late join and a reserved duel. Track the first accepted shot and record each failure at most once per life. Trace `TeleportInitFailed` and reserved startup through first live control.
2. Give both paths one fast payoff in the first 60–90 seconds. Try an immediate useful power and a visible reward target that works on mid-match entry. Keep FFA as the front door while measuring TDM and preserving a clear Duels action. Measure armed play at 60 and 120 seconds and a second playable spawn within ten minutes. Test faster rollover separately, with an optional map vote and a seat that carries over. Give returning players a clear next unlock they can make progress on quickly.
3. Keep both entry paths through the agreed observation window. Use actual first-day playtime and D1 per assignment, plus a consistent post-release retention baseline by source and device. Use the design targets of 7% D1, 10 minutes playtime, 1.4% Home play-through and at most 15% sub-minute Home bounce as broader goals. Fix the page promise now. Measure offer reach end to end before adding expensive products or cutting prices.
