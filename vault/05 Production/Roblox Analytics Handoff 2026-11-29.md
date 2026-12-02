# Draft Duels analytics handoff · November 29, 2026

The owner wants to understand why ads earn clicks, few Home impressions turn into plays, and few new players return. They also want to test whether the fantasy shown in the creative comes through in the first session. This handoff gathers evidence and briefs the next analyst. Experience **10772880160**, place **71551303511506**, live version shown at capture **V1524**.

## Start here

- **Home PTR was 0.85%** on the Home Recommendations report for Last 28 Days. The overview card showed **0.90%** on a seven-day moving average, 33rd shooter percentile. The 28-day new-user Home source row showed **10,193 users with impressions, 199 detail-page visitors, 90 users with plays**, with Roblox reporting **1.99% impression CTR, 42.71% detail-page CTR, 0.88% end-to-end conversion**. Preserve the displayed rates and counts independently because they do not divide back exactly. [Creator Dashboard acquisition](https://create.roblox.com/dashboard/creations/experiences/10772880160/analytics/acquisition)
- **Paid acquisition drove 2,834 of 3,097 new users with plays (91.5%).** The Nov 25 Plays campaign reported **4.2% CTR** with 47,621 impressions. The Nov 28 Plays campaign reported **3.8% CTR** with 114,792 impressions and post-click metrics still processing. [Ads Manager](https://advertise.roblox.com/)
- **29.27% of new users were still playing at five minutes**, and the acquisition table showed **3.34% D1**. Onboarding v3 recorded **2,257 of 2,408** at the first live round, **1,606** with Match 1 saved, **858** with Match 2 saved, and **609** at Match 3. These have different entry populations. [Engagement](https://create.roblox.com/dashboard/creations/experiences/10772880160/analytics/engagement) · [Funnels](https://create.roblox.com/dashboard/creations/experiences/10772880160/analytics/funnels)

## Scope and files

Captured on Nov 29 in the morning Central. Creator Dashboard used Last 28 Days, no additional filters where shown. Engagement CSV filenames give UTC endpoints Oct 31–Nov 28, and the Ads Manager ZIP labels its dates Nov 2–29 UTC. Keep each export's own date fields when joining data. Funnels showed last update Nov 29 at 8:00 AM in the UI. Performance used Last 1 Day. Demographics used Most Recent. The packet includes the original Ads Manager ZIP (daily campaign and creative reports by audience), engagement, Home and custom-event CSVs, and normalized funnel and acquisition tables. The device-split first-session CSV was already in Downloads when this collection began. Its embedded experience ID and aggregate curve agree with the fresh export.

Roblox’s current Discovery guide lists **PTR**, first-play bounce, and qualified sessions per user as separate Home signals. This capture has no standalone current **QPTR** percentage. The earlier vault readout records owner-reported historical QPTR of **0.26–0.69%**, with the source window unverified. Ads Manager counts attributed plays, including later visits under its attribution rules, and its UI gives up to 48 hours for reporting. Therefore a plays ÷ clicks calculation here describes a ratio of attributed events. It cannot measure the probability that a unique clicker immediately entered gameplay. [Roblox Discovery](https://create.roblox.com/docs/discovery) · [Ads Manager reporting](https://create.roblox.com/docs/production/promotion/ads-manager#reporting)

## Acquisition by source

All values below are from the 28-day New Users Funnel. Playtime is cumulative over the first day. A dash represents Roblox's N/A.

| Source | Users with impressions | Impression CTR | Detail visitors | Detail-page CTR | Users with plays | Conversion | D1 | 1D playtime |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Total | 156,939 | 2.96% | 5,322 | 40.28% | 3,097 | 1.87% | 3.34% | 5.3m |
| Sponsored Ads | 143,268 | — | 5,054 | — | 2,834 | — | 3.28% | 5.2m |
| Home Recommendation | 10,193 | 1.99% | 199 | 42.71% | 90 | 0.88% | 4.48% | 5.1m |
| Friends | 324 | 37.96% | 0 | — | 123 | 37.96% | 0.00% | 5.8m |
| Other | 4 | 0.00% | 0 | — | 50 | 0.00% | 11.11% | 8.5m |
| Search | 894 | 1.34% | 12 | 0.00% | 0 | 0.00% | — | — |
| Search Ads | 2,055 | — | 58 | — | 0 | — | — | — |

Teleport, Portal Ads, Featured by Roblox, and Charts showed zero in the visible acquisition rows. The Home tab showed daily averages of **352 users with impressions** and **3 users with plays**, first-play bounce **29.41% under 60s** and **20.59% at 61–180s**, Day 1 playtime **4.8m**, and **1.09** Day 1 qualified sessions per user. The later play-day, playtime, and qualified-session windows displayed blanks, as did intentional co-play. Overall acquisition showed a daily average of 5,526 new-user impressions and 107 new users with plays, plus 144 and 13 respectively for returning users. The 30-day revenue-by-source report had no data.

| Home chart date (UTC) | Users with impressions | Users with plays | Native PTR | Under 60s bounce | 61–180s bounce |
|---|---:|---:|---:|---:|---:|
| Nov 26 | 1,503 | 10 | 0.67% | 30.00% | 20.00% |
| Nov 27 | 6,480 | 57 | 0.90% | 29.31% | 20.69% |
| Nov 28 | 2,216 | 23 | — | — | — |

The native PTR and bounce exports returned two dates. The impressions and plays exports also include Nov 28 and earlier calendar days. A dash marks a missing export row.

### Ads Manager snapshot

Campaign date denotes date in the campaign name. Total cards showed **58.77 ad credits**, **228.5k impressions**, **2k attributed plays**, and **81.7 hours**. The daily ZIP was exported shortly after the UI snapshot, so live impressions and clicks can differ slightly.

| Campaign | Objective | Status | Credits | Impressions | CTR | Clicks | Attributed plays | Credits/play | Playtime | Earnings |
|---|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Nov 29 🔥 | Qualify for Kids & Select | Learning | 0.53 | 1,421 | 3.4% | 49 | Processing | — | — | $0.00 |
| Nov 28 🔥 | Plays | Learning | 15.64 | 114,792 | 3.8% | 4,367 | Processing | — | — | $0.00 |
| Nov 25 🃏 | Plays | Paused | 13.29 | 47,621 | 4.2% | 2,002 | 1,278 | 0.010 | 60.8h | $0.06 |
| Nov 24 🃏 | Qualify for Kids & Select | Paused | 25.61 | 42,578 | 2.9% | 1,254 | 622 | 0.041 | 19.6h | $0.46 |
| Nov 22 🔥 | Plays | Paused | 3.73 | 22,127 | 1.8% | 409 | 128 | 0.029 | 1.3h | $0.00 |

The largest Nov 25 creative reported **41,197 impressions, 1,829 clicks, 4.4% CTR, 1,200 attributed plays, and 56.8h**. The largest Nov 28 creative reported **60,236 impressions, 2,602 clicks, 4.3% CTR** with plays pending. Creative rows displayed the generic label “Creative.” Use ad IDs/names from the export and verify which artwork they correspond to before assigning performance to a theme. The mature campaign ratios (attributed plays ÷ clicks) are **63.8%, 49.6%, and 31.3%** for Nov 25, 24, and 22. The earlier vault’s **102 plays / 802 clicks** is a separate snapshot with unresolved scope. Some newer export rows have zero plays during the processing window, and the Qualify campaigns have blank fields in the CSV even when dashboard totals are visible.

## Engagement and retention

28-day engagement cards displayed **114 daily active users**, **108 new / 6 returning** daily, **6.3 min** average daily playtime, **5.3 min** average session, **4.6 min new / 11.4 min returning** average session, **136 sessions/day**, **12.0 play hours/day**, and **269** average of the daily rolling MAU metric. The overview benchmark cards displayed **5.8 min** average playtime (16th percentile), **3.34% D1** (13th), and **0.00% D7** (17th). The overview displayed zero payer conversion and average revenue per paying user. Acquisition monetization displayed 0.00% D1/D7 payer conversion and 0.00 D1/D7 revenue per eligible new user with D30 unavailable. The Economy dashboard showed setup guidance, and Journeys showed instrumentation guidance.

### Daily engagement export

| November UTC | DAU | New | Returning | Sessions | Average session | New-user session | Average daily playtime |
|---|---:|---:|---:|---:|---:|---:|---:|
| 22 | 5 | 2 | 3 | 32 | 9.89m | 3.85m | 63.31m |
| 23 | 13 | 8 | 5 | 54 | 15.39m | 6.12m | 63.93m |
| 24 | 316 | 309 | 7 | 373 | 5.72m | 4.88m | 6.75m |
| 25 | 352 | 339 | 13 | 442 | 5.57m | 4.83m | 7.00m |
| 26 | 981 | 958 | 23 | 1,104 | 4.81m | 4.62m | 5.42m |
| 27 | 324 | 284 | 40 | 370 | 5.04m | 4.79m | 5.75m |
| 28 | 1,255 | 1,223 | 32 | 1,411 | 4.55m | 4.45m | 5.11m |

### First-session retention by elapsed time

| Segment | 30 sec | 60 sec | 2 min | 3 min | 5 min | 10 min | 15 min | 30 min |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| All, fresh export | 94.28% | 82.84% | 60.73% | 46.04% | 29.27% | 11.57% | 5.50% | 1.18% |
| Phone, device export | 96.10% | 84.57% | 63.86% | 48.94% | 31.33% | 12.22% | 5.28% | 1.20% |
| Tablet, device export | 92.66% | 80.28% | 54.43% | 41.74% | 26.76% | 10.70% | 5.05% | 0.61% |
| Computer, device export | 93.84% | 83.99% | 59.85% | 44.09% | 26.11% | 10.84% | 6.65% | 2.46% |
| Console, device export | 88.34% | 77.30% | 57.67% | 41.41% | 26.99% | 10.74% | 6.13% | 0.61% |

### Retention cohort table

| First-play cohort | Users with plays shown | D1 | D2 | D3 | D4 |
|---|---:|---:|---:|---:|---:|
| Nov 27 | 281 | 1.76% | — | — | — |
| Nov 26 | 763 | 3.34% | 1.88% | — | — |
| Nov 25 | 339 | 4.13% | 1.47% | 0.59% | — |
| Nov 24 | 307 | 3.24% | 2.27% | 0.32% | 0.65% |
| Nov 23 | 8 | 25.00% | 0.00% | 12.50% | 0.00% |
| Nov 22 | 2 | 50.00% | 0.00% | 0.00% | 0.00% |

The Retention page's 28-day cards showed **3.37% D1**, **100% D7**, D30 unavailable, and **43.82%** stickiness (DAU/MAU). The Acquisition D7 value was also 100% overall and for Friends, with Sponsored and Home unavailable. The overview instead showed 0% D7. Keep those views and eligibility windows distinct. The visible high-volume cohorts were too recent for a mature D7 read at capture. Engagement and retention cohort tables give different counts for some dates.

## In-game funnels

**Onboarding_v3**, by user, is the latest onboarding sequence identified in source. Its entry is *Save ready*, so it cannot count departures before that event. Roblox fills earlier steps when a later step logs. For example a 4–0 winner can be credited with R5–R7, and a player who moves straight to Match 2 can be credited for Locker steps. Number of steps completed and number of actions literally taken can differ. The four-win onboarding script and telemetry are in `src/shared/Config/Onboarding.luau` and `src/lobby/server/Telemetry.luau`. [Roblox funnel counting](https://create.roblox.com/docs/production/analytics/funnel-events) · [Project step definitions](../04%20Tech/Onboarding%20Funnel%20v3.md)

| Outcome | Users | % of save-ready cohort |
|---|---:|---:|
| Save ready | 2,408 | 100.00% |
| Loading closed | 2,380 | 98.84% |
| Match 1 queued | 2,358 | 97.92% |
| Match 1 server reached | 2,304 | 95.68% |
| M1 R1 live | 2,257 | 93.73% |
| M1 R1 done | 2,196 | 91.20% |
| Match 1 saved | 1,606 | 66.69% |
| Back in lobby | 1,356 | 56.31% |
| Locker callout shown | 1,331 | 55.27% |
| Locker opened from callout | 1,119 | 46.47% |
| First gun unlocked | 1,088 | 45.18% |
| Match 2 started | 1,076 | 44.68% |
| Match 2 saved | 858 | 35.63% |
| Match 3 started | 609 | 25.29% |

Of the 1,799 entrants absent by Match 3, the differences between adjacent recorded steps sum to **151** before R1 live, **238** within M1 live-to-done steps, **410** between M1 done-to-next-live steps, **3** from the final round step to M1 save, **530** from M1 save to M2 start, **218** from M2 start to save, and **249** from M2 save to M3 start. These are where users stopped advancing on the chart. A stop can include delayed follow-up, a branch, a technical failure, or a player leaving, and this table cannot identify the reason. Use the CSV for all 27 steps and exact prior-step rates.

| Supporting funnel | By user, entry → last step | By session, entry → last step |
|---|---|---|
| Onboarding (older) | 4,285 → 1,447 Match 2 saves (33.77%) | — |
| Onboarding_v2 (older) | 3,342 → 886 Match 3 starts (26.51%) | — |
| Match | 4,278 → 2,808 match saves (65.64%) | 9,450 → 6,739 match saves (71.46%) |
| MapFlow | 4,326 → 3,005 match completions (69.46%) | 9,262 → 6,916 (74.67%) |
| Matchmaking | 2,144 → 1,800 found → 1,754 teleport requested (81.81% cumulative) | 5,392 → 4,163 found → 4,082 requested (75.70%) |
| OnboardingCase (older free skin case) | 1,159 → 860 Backpack opens → 812 case opens → 596 equips (51.42%) | — |
| Case opening | 835 eligible → 833 saved (99.76%) | 927 → 925 (99.78%) |
| SeasonPass_S1 | 319 tier 1 → 74 claims → 9 premium prompts (2.82%) | — |

Rows are mixed-window by default, and some legacy tabs showed step-name warnings. The older funnel definitions differ and populations overlap. Matchmaking ends at **teleport requested**. Compare this with onboarding's **server reached** only after matching branch, build and cohort.

### Explore custom-event exports

The native daily files cover Nov 2–29 UTC. The Nov 29 bin may still be accumulating. Counts are events, so the same player can contribute multiple times. The `MatchLeft` export includes three breakdowns. Field 1 is phase, field 2 is score state, and field 3 combines player or match kind with device. Source sends round as the event value, so the counts export preserves the phase, score and device breakdowns and drops per-event round numbers. `MapLeftEarly` fields 1 and 2 are map and mode. Gun, queue mode, and match-end choice are field 1 in their respective files. Save-ready and queue-wait exports use **Average** of logged seconds, and the others use **Count**. Queue wait is measured on the found-match telemetry path. Save-ready seconds measure the logged server-side save-load step. [Creator Dashboard Explore](https://create.roblox.com/dashboard/creations/experiences/10772880160/analytics/explore)

| Event | Nov 26 | Nov 27 | Nov 28 | Nov 29 |
|---|---:|---:|---:|---:|
| MatchLeft | 527 | 153 | 685 | 614 |
| MapLeftEarly | 527 | 153 | 685 | 614 |
| MatchEndChoice | 1,392 | 484 | 1,559 | 1,884 |
| Queue cancelled | 228 | 96 | 152 | 355 |
| Queue launch failed | 2 | 1 | 7 | 17 |
| GunUnlocked | 0 | 0 | 71 | 164 |
| Avg queue wait seconds | 10.741 | 13.508 | 11.118 | 6.970 |
| Avg save-ready seconds | 0.143 | 0.223 | 0.167 | 0.178 |

## Audience and performance

Creator Overview showed **Public**, audience **Ages 16+ and trusted friends**, and V1524 live. Manage Audience marked **Reach 100 highly engaged players** incomplete. It showed game details and content rating complete and the Kids & Select publishing fee waived. The earlier vault check described a live page that still promised gun drafting, and a set of posed sniper images with no gameplay video. Treat the page copy and assets from that note as a dated observation. [Audience reach settings](https://create.roblox.com/dashboard/creations/experiences/10772880160/audience-reach) · [Earlier page and funnel readout](Funnel%20Readout%202026-11-29.md)

Activity History displayed publishes on Nov 29 at **1:20 AM** and **2:13 AM**, followed by a name update at **3:52 AM**. It showed multiple Nov 28 publishes, including **8:15 PM** and **10:50 PM**, and publishes paired with shutdowns around **2:26 PM**, **6:06 PM**, **6:49–50 PM**, and **7:25 PM**. These are UI-displayed timestamps. The activity list did not identify commit contents or when all existing servers adopted each build. [Activity History](https://create.roblox.com/dashboard/creations/experiences/10772880160/activity-history)

The Demographics report showed 1,902 MAU as of Nov 27. Age **21+ 63.8%**, **18–20 32.1%**, **16–17 4.3%**. Gender **male 74.2%**, **female 13.8%**, **unknown 12.2%** as displayed. Country **US 30.7%**, **Mexico 10.6%**, **Indonesia 8.2%**, **Brazil 4.9%**, **Thailand 4.8%**, **Philippines 4.2%**, **Colombia 2.4%**, **Argentina 2.2%**, **Saudi Arabia 1.9%**, **Ukraine 1.6%**. Language **English 48.6%**, **Spanish 23.7%**, **Indonesian 7.8%**, **Portuguese 5.3%**, **Thai 4.0%**, **Russian 2.3%**, **French 2.2%**, **Arabic 1.9%**, **German 1.1%**, **Italian 0.7%**. Demographics and the rolling MAU export differ slightly in the Nov 27 count.

Performance Last 1 Day displayed **1.8 min** session time by place, **0.13%** crash rate, **1** crash, **46 FPS**, **1.37 GB** client memory, **23.40%** client memory usage, **7.208 ms** client CPU, **1.327 ms** server CPU, and **223 MB** server memory. Server memory by age displayed **34.30%** growth over the tracked server lifecycle. No unexpected OOM-exit data was shown. The live mix in the performance panel was 24 players across 28 servers, with 15 phone, 6 console, 2 computer, and 1 tablet. This device mix is an instant snapshot. Whole-experience average session time and performance’s time by place use different metrics. [Performance & Stability](https://create.roblox.com/dashboard/creations/experiences/10772880160/analytics/performance)

## Brief for the next analyst

**Answer three questions in plain language.** Where do eligible players stop between impression, click, play, and meaningful play on each source? Where do they stop within the first session and before returning on D1? What evidence would distinguish a weak creative-to-game promise from problems with access, match pacing, technical friction, opponent experience, or the reward for playing another match?

1. Use the raw counts and the smallest clean comparison windows. Quantify the largest opportunities with conditional rates, absolute volume, and the limitations of each denominator. Keep Home, Ads Manager attribution, and in-experience measurement distinct. Reconcile the older ads snapshot with this packet only if its campaign, creative, window, and metrics can be identified.
2. Split onboarding by first-step cohort day, build, source, platform, and where possible opponent type. Compare fresh cohorts only after enough time has elapsed for their outcome. Use MatchLeft phase/round/score/first-match device, queue stop reasons, map exits, and timing events to test the indicated drop points. Map funnel event labels to the version each cohort actually played.
3. Compare the specific ads attracting players with the live detail page and the first 30 seconds, 3 minutes, and second match. For the fantasy, identify what a player can see, control, and earn. Ask whether the ad is selling marksmanship, power combos, progression, or another promise. Score the strength of the evidence for each explanation and say what would disprove it. The project owner previously put an immediate sniper trial on hold. Keep that ownership decision visible while testing alternatives.
4. Return a ranked set of proposed tests with a primary metric, denominator, target cohort, guardrails, and an observation window. Specify which conclusions are strong enough to act on, which require clean telemetry, and what game or page changes would follow each result.

### Evidence still needed

- Creative asset mapping, a matching dated source for historical QPTR, and more days of Home PTR/bounce. A breakdown of the detail-page Play button by eligibility and device would be useful if Roblox surfaces it. No causal estimate for the 16+ reach restriction is in this packet.
- Refreshed Ads Manager post-click results after processing. The exports do not identify unique landing-page-to-first-join conversion across all devices.
- Filtered v3 cohort tables, power-use telemetry, per-event round distributions, and version-to-commit and rollout mappings. Confirm which changes were published before using any mixed-window cohort as a build comparison.
- Mature D7 and D30 cohorts, and qualitative evidence of first-session experience by source and device. The vault records older analyses and Studio tests. Their version, audience and conditions may differ from production. [Earlier readout](Funnel%20Readout%202026-11-29.md) · [Mobile and loading pass](Playtests/2026-11-29%20Mobile%20and%20Loading%20Pass.md)
