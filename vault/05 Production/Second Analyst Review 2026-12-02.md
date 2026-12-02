# Second analyst review, December 2, 2026

Read-only review for the owner. Brief: [Claude analytics handoff](Claude%20Handoff%20-%20Draft%20Duels%20Analytics%202026-12-01.md). Baseline: [evening launch audit](Arena-Launch-Readout-2026-12-01.md#evening-launch-audit). Nothing in the game, the dashboard, ads or prices was changed.

## What was measured

- **Read at:** Dec 2, 12:00–12:40 a.m. Central. Funnels say "Data last updated Dec 1, 10:00 PM" (Central). Explore uses the same refresh.
- **Live build:** **V1642** (published Dec 1 7:56 a.m., servers restarted then). No publish since. Place saves V1643–V1653 (latest Dec 1 11:11 p.m.) are unpublished. The repo has 76 uncommitted files on top of `6d466ac9` (Dec 1 3:21 a.m.). **Every number here measures live V1631–V1642. None of it measures the checkout** (menus at 0, aim, kill heal, practice retry, MatchReady, TDM outlines, Old Town). [Activity history](https://create.roblox.com/dashboard/creations/experiences/10772880160/activity-history) · [Version history](https://create.roblox.com/dashboard/creations/experiences/10772880160/places/71551303511506/version-history)
- **Page copy changed Dec 1 11:08 p.m.** Activity History logs "Experience description was updated". The live description now leads with ARENA (FFA/TDM), DUELS, POWERS, UNLOCK and the group gift. Treat that minute as the acquisition cut-over. Ads were paused at the audit. Realtime CCU was 4 at 12:09 a.m.
- **Filters:** funnels are by user unless marked by session, last 7 days. Arms use Custom Field 3. Denominators are each arm's step 1 (`Put on a side`) in the same funnel. `SessionMinutes` and `Return` are Explore, unique users, last 7 days, cumulative, by Field 3.

## Bottom line

1. **Straight-in wins the first fight by 25 points and buys almost nothing after it.** Second match +1.7 points (CI −0.8 to +4.1). Visits reaching 10 minutes are **identical (5.13% vs 5.19%)**. Practice is ahead at 3 minutes, which is mechanical because the lesson itself takes time, and slightly ahead at 20 minutes on tiny counts. The decision metric (D1) is not in yet: 5 vs 5 returners so far.
2. **Practice loses 19.5% of its players in rounds 2–4** (after Frost lands, before "Practice over", which includes Skip). Load-to-control, first hit and Arena arrival each lose under 2.5%. Practice is not broken. It is long.
3. **Zero sales is a reach problem first.** In 7 days only ~40 users saw any Robux prompt (21 season, 7 skin, 6 bundle, 2 case, 2 skip, 1 coins, 1 starter), some of them the owner's testers. On live V1642 the PASS button unlocks at match 3, which only 1.6–1.9% of new players reach. Price can't be judged yet.
4. **The A/B can't finish on organic traffic.** At ~950 per arm the smallest D1 change it can detect is about **2.5 points** (4% → 6.5%). Without ads, new players are roughly 10 a day. The Dec 1 cohort is the read.
5. **TDM's rollover looks weaker than FFA's:** 38% of ended TDM sessions start another match vs 54% for FFA, and only 41% of TDM ends vote. That is 73 ended sessions, CI 27–50%.

## 1. First session A/B

### Funnel (`FirstArena_v2`, by user, 7 days)

| Step | Practice | Straight | Straight − practice (95% CI) |
|---|---:|---:|---:|
| Put on a side | 935 | 982 | |
| In the arena | 703 (75.19%) | 962 (97.96%) | |
| First fight | 657 (70.27%) | 935 (95.21%) | **+24.95** (+21.7 to +28.2) |
| Qualifying first finish | 125 (13.37%) | 153 (15.58%) | +2.21 (−0.9 to +5.4) |
| Second match | 69 (7.38%) | 89 (9.06%) | +1.68 (−0.8 to +4.1) |
| Third match | 15 (1.60%) | 19 (1.93%) | +0.33 (−0.9 to +1.5) |

Among players who fought, practice keeps them as well or better: second match 10.5% vs 9.5%, 10-minute visit 7.3% vs 5.5%. That group is selected because practice filtered out early leavers, so don't treat it as causal. [Practice](https://create.roblox.com/dashboard/creations/experiences/10772880160/analytics/funnels?tab=FirstArena_v2&filter_CustomField3=practice) · [Straight](https://create.roblox.com/dashboard/creations/experiences/10772880160/analytics/funnels?tab=FirstArena_v2&filter_CustomField3=straight)

### First-day playtime proxy (`SessionMinutes`, unique users reaching the mark in a visit)

| Visit reached | Practice | Straight | Difference (CI) |
|---|---:|---:|---:|
| 3 min | 369 (39.5%) | 273 (27.8%) | −11.7 (−15.9 to −7.5) |
| 5 min | 179 (19.1%) | 159 (16.2%) | −3.0 (−6.4 to +0.5) |
| 10 min | 48 (5.1%) | 51 (5.2%) | +0.1 (−1.9 to +2.0) |
| 20 min | 13 (1.4%) | 5 (0.5%) | −0.9 (−1.8 to 0.0) |

`SessionMinutes` fires per server visit (`Telemetry.visit`), so a duel teleport ends the count. 11 users at 3 minutes had no side (Field 3 empty). [Explore](https://create.roblox.com/dashboard/creations/experiences/10772880160/analytics/explore?metric=CustomEventsV2&filter_CustomEventName=SessionMinutes&filter_AggregationType=CountUser&breakdown=CustomField3&breakdown=CustomField1&chartType=bar&rangeType=Last7Days&granularity=Cumulative)

### By device (`FirstArena_v2` × Platform)

| | Practice first fight | Straight first fight | Practice second | Straight second |
|---|---:|---:|---:|---:|
| Phone | 367/511 (71.8%) | 506/534 (94.8%) | 40 (7.8%) | 55 (10.3%) |
| Computer | 57/79 (72.2%) | 67/72 (93.1%) | 9 (11.4%) | 8 (11.1%) |

Phones are about 55% of both arms. The rest is tablet, console or unknown. The pattern is the same on phones. Computer samples are too small to read. Home × phone × path can't be read: the funnels have no acquisition-source filter, and Home sent about 8 new players a day.

### Where practice loses people (`OnboardingPractice_v1`, 947 users; phone 516)

| Stretch | Lost (all) | Lost (phone) |
|---|---:|---:|
| Load to control (`Practice started → Ready to fire`) | 13 (1.4%) | 6 (1.2%) |
| First shot lands (`→ First hit`) | 18 (1.9%) | 12 (2.4%) |
| Card pick + Frost lands | 22 (2.4%) | 11 (2.2%) |
| **Rounds 2–4 (`Frost slowed → Practice over`)** | **174 (19.5%)** | **84 (17.2%)** |
| Practice over → in Arena | 16 (2.2%) | 8 (2.0%) |
| Arena → first fight | 40 (5.7%) | 26 (6.6%) |

"Practice over" counts done, skip and failed. The 174 left during the Dash/Updraft, Molly and Glitched rounds without pressing Skip. Straight's own funnel (`OnboardingStraight_v1`, 984) loses most at `Respawned → First match end` (789 → 249), which is the late-join and leave-mid-match problem the Arena funnel shows too.

### A/B decision

**No winner yet. Keep both arms and keep assignment as it is.** The smallest data that settles it:

1. **D1 per arm for the Dec 1 cohort.** `Return` uses UTC calendar days (`os.time() // 86400`). Players assigned after 6 p.m. Central fall on the next UTC day, so the whole cohort's D1 is complete only after **Dec 3 6 p.m. Central plus the dashboard refresh. Read on Dec 4.** Use `Return` D1 unique users ÷ step 1 per arm.
2. **Decision rule.** If straight's D1 is not at least ~2.5 points better (the detectable size at this sample), playtime is level and practice's only clear cost is the 19.5% in rounds 2–4. Then the next test is **straight vs a one-round practice** (Frost only, then Arena), not either current arm as the winner. If straight is clearly better on D1, make straight the default.
3. **Caveats.** The cohort mixes V1631–V1642 (assignment began Dec 1 1:35 a.m.). Because `Return` follows UTC days, an evening player counts as "D1" for a return a few hours later. Both arms share that bias, so the comparison holds but the level is not Roblox's D1. `FirstSessionStep` carries the place version in Field 3 if a V1642-only check is wanted.

### What would confound a before/after (annotate each)

- **Arm-specific code in the checkout:** practice spawn serialization, retry and fallback (`LessonService`), the failure kept out of "Practice over", and guide changes (`GuideController`). The next publish changes arm A only. **Close the Dec 1 read before publishing, or treat post-publish assignments as a new test** (a new funnel name such as `FirstArena_v3` gives a clean cut).
- **Shared changes that can interact with the arms:** Locker, Backpack, **Pass and Party** at 0 matches (`Config/Onboarding` sets all four to `at = 0`, not just Locker and Backpack). Also touch aim, the 15 HP kill heal, MatchReady, and Old Town in rotation.
- **Audience:** description change Dec 1 11:08 p.m., ads paused, and any new creative. A cohort that is mostly organic is a different population from the ad cohort.

## 2. Recurring Arena and duels (7 days, by session)

| Funnel | In | 1 min | 3 min | End | Voted | Next match |
|---|---:|---:|---:|---:|---:|---:|
| FFA `ArenaMatch_v1` | 1,912 | 1,384 (72.4%) | 840 (43.9%) | 689 (36.0%) | 428 (22.4%) | 375 (19.6%) |
| TDM `TeamMatch_v1` | 197 | 150 (76.1%) | 93 (47.2%) | 73 (37.1%) | 30 (15.2%) | 28 (14.2%) |

- **The biggest recurring loss is minute 1 → 3** (FFA loses 39% of those still seated). That is where a first-minute goal should land.
- After an end, FFA keeps 54% and TDM 38%. TDM's vote step is the weak one (41% of ends vote vs 62%). TDM is small and rollover can switch modes, so check that the TDM results and vote screen behave the same before redesigning anything.
- `SpawnDeath` totals 30 in 7 days (BigArena 5, Canyon 10, Dockyard 5, Foundry 10), which looks low. Spawn deaths are not today's problem. A rate needs deaths per map as the denominator.
- **Matchmaking (by session):** 8,046 searches → 6,328 found (78.7%) → 6,227 teleport requested (77.4%). There is still no step after the teleport (reserved arrival, `MatchReady`, first controllable round), so the duel loss after teleport is unmeasured.
- `ArenaQuit` by Field 1 could not be read reliably: the bar view's labels and values don't line up. Re-read it as a table export.

## 3. Errors and performance (V1642, last day)

5,567 errors and warnings. Top signatures and the checkout's answer:

| Count | Signature | In the checkout |
|---:|---|---|
| 2,585 | `Player:Move called, but player currently has no character` (client) | Fixed: `TouchController` and `MovementController` now require a parented body with a Humanoid. This is per-frame log spam and says little about how many players were hit. |
| 865 | Remote event discarded (no `OnClientEvent`) | **Not identified.** The signature has no remote name. Log the remote name on the client before choosing a fix. |
| 424 + 79 | Animation failed to load (server + client) | Not addressed. Up from 180 at the evening audit. |
| 314 + 77 + 33 + 31 + … | `[MovementGuard] lobby corrections` | Not addressed. These are counts per minute and server, not per player. |
| 136 + 52 + 16 + 15 + 7 | Sound load failures (DNS, NetFail, **HTTP 429** new, timeout, SSL) | The 429 points to too many sound requests at once. Preload fewer at startup. |
| 61 | AnimationTrack limit of 64 exceeded | Not addressed. Something keeps loading tracks without stopping or releasing them. |
| 24 + 12 | `[Onboarding] rejected OnboardingRequest: rate` | The rate limiter is hitting real clients. Check the client's retry loop. |
| 7 | Backdrop timeout (Vote) | The new MatchReady-on-vote path is meant to remove this. |

**Affected sessions and recovery rates can't be computed from the dashboard.** As an upper bound: 140 empty-hands recoveries and 56 draft re-fetches against ~1,900 FFA sessions means at most 7% and 3% of sessions. Fix: one `Recovery` event per life with Field 1 = `hands ok|fail`, `draft ok|fail`, `cover ok|fail`, Field 2 = mode and map, and Roblox's own device split. That gives affected sessions and recovery rate by mode and device.

Performance cards (Overview, 7-day): client crash 0.00%, client FPS 50, server memory 277 MB, session time by place 3.0 min. The half-hour medians in the [evening audit](Arena-Launch-Readout-2026-12-01.md#performance-and-errors) still stand (phone P10 FPS 34.1 → 37.9 after the restart, phone session 3.67 → 2.87 min, different traffic). No new build has shipped, so there is nothing new to compare.

## 4. Retention and acquisition

- No new mature cohorts. Built-in D1: Nov 29 3.70% of 2,212, Nov 28 5.64% of 1,207. The 7-day card: D1 4.01% (shooter median 7.71%), playtime 5.7 min (13.0), play-through 0.97% (1.45%), payer conversion 0.00%. The Dec 1 cohort's built-in D1 lands about Dec 3. [Retention](https://create.roblox.com/dashboard/creations/experiences/10772880160/analytics/retention)
- Weekly plays from ads: 6,216. Ads are paused. The page copy change (Dec 1 11:08 p.m.) and any future creative change are the comparison points. Don't compare Home play-through across the change without the annotation. Home bounce mixes all cohorts.

## 5. Monetization

| Stage (7 days) | Evidence |
|---|---|
| Offer reach | PASS hidden until match 3 on live (`Onboarding.UNLOCKS` `BattlePass at = 3` in V1642). New players reaching match 3: 1.6–1.9%. |
| Season pass | `SeasonPass_S1`: 764 tier 1 → 173 free claims (22.6%) → 18 premium prompts. No "pass opened" step, so the 77% who never claim can't be told apart from the ones who never saw it. |
| Prompts | `Robux prompt` unique users: season 21, skin 7, bundle 6, case 2, seasonSkip 2, coins 1, starter 1. |
| Purchases | 0 Robux in 28 days. `Robux receipt granted` not seen. |
| Free case | `OnboardingCase`: 481 granted → 437 opened → 154 equipped (35% of openers). `Case opening` saved 474/475. |

**Code finding:** on V1642 a skin purchase intent that never cleared (player left mid-prompt) made that skin answer "busy" forever. The checkout adds a TTL (`RobuxService.promptSkin`). It's a small edge case, but ship it.

**Verify first, in this order:**
1. After the next publish, the owner buys the **67 R$ Starter Bundle** on the live game and checks the item arrives and `Robux receipt granted` logs. That proves prompt → receipt → grant on a real server.
2. Add `Offer` events: Field 1 = `viewed|inspected|prompted|granted|equipped`, Field 2 = product, Field 3 kept for the side. Then reach, interest and conversion can be read separately.
3. Read reach for a week with the PASS at 0 matches before touching any price.

**Then test one guaranteed cosmetic after an earned moment:** on the results screen after the first qualifying finish (or the first ×3 streak), show one named skin on the player's own gun, priced like the Starter Bundle (67 R$). Fixed item, no random odds. One tap to preview on the gun, one to buy, equipped on purchase. No timers, no fake scarcity, and shown once per player. Measure viewed → inspected → prompted → granted → equipped per arm. It fits the [shop look verdict](../02%20Art/UI%20Shop.md) only after the owner picks the art.

## 6. Three next tests, ranked by expected player impact

1. **A first-minute payoff in every life.** Spawn with one useful power already drafted, plus one visible goal on the HUD ("first takedown: +15 HP and coins", tied to the new kill heal). *Why first:* it touches every Arena session at the biggest controllable drop (minute 1 → 3, 39% of FFA sessions still seated) and the 80%+ of first fighters who never finish. *Metrics:* share reaching 3 minutes, first kill within 60 s of the first spawn, second controllable spawn, `SessionMinutes` 5 and 10. *Assignment:* per player, **after the onboarding A/B closes**, encoded in Field 3 (e.g. `straight-a`/`straight-b`) so the arms stay filterable. *Guardrails:* spawn deaths, match length, phone vs PC kill share.
2. **Shorter results → next spawn with an optional vote.** Keep the seat, let the vote run as an overlay during the first seconds of the next match, and aim for 20 s or less from results to a controllable spawn. *Applies to* the 36% who reach an end, which is why it ranks second. *Metrics:* end → next match (FFA 54%, TDM 38%), seconds from results to control, voters vs non-voters. *Assignment:* alternate per server match (rollover is a server event), with mode logged, so the TDM and FFA effects stay separate.
3. **Old Town and TDM readability on phones.** This is a release gate more than an A/B. Run the map protocol below plus a colour-vision and real-phone check before Old Town carries real traffic.

Not on the list but next in line: **one-round practice vs straight**, decided by the Dec 4 read.

## 7. Map comparison protocol (Old Town vs Foundry / Dockyard)

Compare **within one mode**, binned by **real players in the match (1, 2–4, 5+)** and **join stage (`s1` vs later)**, over the same days:

| Measure | Source | Status |
|---|---|---|
| First contact (s from spawn to first damage dealt or taken) | new `Contact` event, value = seconds, Field 2 = mode and map | to add |
| Spawn deaths in the first 3 s | `SpawnDeath` ÷ spawns per map | exists; add spawns as the denominator |
| Bot stalls | server count of Roam/Cover stalls per map per match | Studio prints only; log as an event |
| Time fighting at 60 / 120 s | share of seated seconds with damage in the last 5 s | to add |
| Low-tail FPS | client P10 per map, sent once a match through a rate-limited remote | to add; Old Town has thousands of parts plus the out-of-bounds town, and phones already show OOM exits |
| Second playable spawn | `AR second` / respawn with control per map | exists in part |

**Colour vision:** the TDM ally is `#55BFFF` and the enemy `#FF5A51` (`Config/Arena`). A blue/red-orange pair holds up under protan, deutan and tritan simulation. Note that **allies get the stronger fill (0.68) and enemies nearly none (0.94)**. Check on a phone in smoke, low graphics and backlight that enemies still pop more than allies, and capture through a CVD simulator. **Real phone:** one mid-range Android and one iPhone, FFA and TDM on Old Town, 10 minutes each, noting first contact, route finding back from a death, and FPS.

## 8. Recommendation

**Ship (one publish, with an annotation at the publish minute):**
- Reliability: practice spawn retry and fallback, MatchReady on the vote UI, teleport retry coalescing, Humanoid checks, bounded reflows, the skin-intent TTL.
- Reach: Locker, Backpack and **Pass** at 0 matches, plus the group gift → case link. These are what make monetization readable at all.
- Touch aim and the 15 HP kill heal, as global changes with guardrails. They are not measurable without a holdout, so say so.
- TDM outlines with the settings toggle. Old Town is fine to ship, because map effects separate by Field 2 within a period, but run the phone FPS check first.

**Test:** the three above, starting only after the Dec 4 onboarding read.

**Needs more data:** the onboarding winner (D1, Dec 4), price (reach first), TDM rollover (a bigger sample), Old Town (the protocol above), and the dropped-remote signature (needs the remote name).

## What is still uncertain

- D1 by arm: 5 vs 5 so far. Built-in D1 for Dec 1 is not mature.
- Whether the 865 dropped remotes, 503 animation failures and 140 empty-hands recoveries hit many players or a few, repeatedly.
- Whether the 19.5% practice loss is boredom, difficulty or a stall on one round. Per-round steps would answer it.
- Practice vs straight among ad players vs organic players. There is no source filter on custom funnels.
- How the checkout behaves on a real network and real phones. Only Studio has run it.
