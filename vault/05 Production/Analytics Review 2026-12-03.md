# Analytics review, December 3, 2026

Read-only review of the live game (release published Dec 2 12:38 a.m. Central), read at about 2:45 p.m. Central. Funnels: "Data last updated Dec 3, 1:00 PM". Explore's daily engagement and acquisition data ends Dec 1. Ads paused since Dec 1. Before this: [Second analyst review](Second%20Analyst%20Review%202026-12-02.md).

## Bottom line

1. **Home Recommendations is now the main source and it works on the page, not in the game.** New users from Home: 57 / 64 / **141** (Nov 29 / 30 / Dec 1). Play-through rate is **2.04% (65th percentile of shooters)**, the only benchmark above median. Home players play a bit longer on day 1 (4.8–7.0 min vs 4.2–5.7 from ads), but their D1 is no better (0–4.35%).
2. **Session time by place rose to 4.5 min (+11.9%)** mostly because the cheapest ad traffic stopped and the Dec 2 fixes shipped. It is a real improvement in the mix, not proof the game holds people longer.
3. **Retention is the problem, and it has not moved.** 7-day D1 **3.41% (10th percentile; median 7.64%)**, playtime 5.4 min (11th; median 13.0), D7 0.00%. Built-in D1 by cohort: Nov 27 5.78% (ads) → Nov 28 3.93% → Nov 29 2.79% → Nov 30 2.07%. Home sends players based on these numbers, so Home traffic will stay small until D1 and playtime move.
4. **The A/B has no winner, and neither arm fixes retention.** Custom `Return` D1 (Dec 1 cohort, not yet complete): straight 20/949 (2.1%) vs practice 12/881 (1.4%), difference inside noise. Both are ~2%.
5. **There is no 25% loading loss.** The Onboarding_v4 drops are a measuring error (below). Real load-to-control loss is ~2%.
6. **Errors are down 44% and none is player-blocking.**

## Onboarding_v4 is measuring a flow that no longer exists

Onboarding_v4 (Nov 29) describes practice → lobby → Beginner duel. Since the arena-first session (Dec 1):

- **"Ready to fire" (−29% over 7 days, −34% last day):** sent only by the practice lane (`FirstSessionService` REACHED `ready = "control"`). Straight-in players (half of all new players) never send it. Roblox counts a skipped step as passed only when a later step arrives, so every straight-in player who never queues a duel shows as lost here.
- **"Lobby on screen → First move in lobby" (−44%):** `lobby` fires when practice ends, then `toArena` walks them into the Arena. `moved` only counts a move while `PlayZone == "Lobby"`, so anyone walked straight in shows as lost.
- **What the right funnels say:** `OnboardingPractice_v1` (practice2): Practice started 184 → Ready to fire 180 (**97.8%**) → First hit 178 → … → Practice over 154 → **In the arena 152 (98.7%)**. `FirstArena_v2` (straight2): put on a side 170 → in the arena 168 (**98.8%**). Loading screen closed: 98.7% of saves.

**Done:** Onboarding_v4 is taken off the funnel list in `LobbyServer/Telemetry` (`FUNNELS`), so after the next publish it stops adding misleading bars. Its steps still log as `FirstSessionStep` events. [Onboarding Funnel v4](../04%20Tech/Onboarding%20Funnel%20v4.md) is marked retired.

## First session A/B (FirstArena_v2, by user, 7 days)

| Step | practice (Dec 1) | straight (Dec 1) | practice2 (Dec 2 release) | straight2 (Dec 2 release) |
|---|---:|---:|---:|---:|
| Put on a side | 881 | 949 | 181 | 170 |
| In the arena | 77.8% | 98.7% | **84.0%** | 98.8% |
| First fight | 72.9% | 96.2% | 79.0% | 97.7% |
| First match end | 14.0% | 16.3% | 16.0% | 16.5% |
| Second match | 7.7% | 9.7% | **12.2%** | 8.2% |
| Third match | 1.8% | 2.4% | 4.4% | 2.9% |
| D1 (`Return`, partial) | 1.4% | 2.1% | — | — |
| Visit reached 3 / 5 / 10 min | 42 / 20 / 5.6% | 29 / 17 / 5.5% | 40% / — / — | 35% / — / — |

- The release's practice fixes worked: practice loses 12% in rounds 2–4 (was 19.5%) and 84% reach the Arena (was 78%).
- practice2 leads at the second match by 4 points, but on ~175 per arm the 95% interval is about ±6 points. Not a result.
- **Decision rule (unchanged):** read the Dec 1 cohort's D1 on Dec 4. If straight isn't clearly worse, make straight the default and stop spending time on this test: the arms differ by less than the gap to a healthy D1.

## Where players are really lost

| Funnel (7 days, by user) | Loss |
|---|---|
| Arena: first fight → first match end | **80–83% never see a match end** (both arms) |
| FFA `ArenaMatch_v1`: in → 1 min → 3 min → end | 1,819 → 72% → 42% → 35% |
| TDM `TeamMatch_v1`: end → voted | 82 → 32 (39%) |
| Duel `Match` (last day): server ready → match saved | 41 → 29 (**71% finish**) |
| `Matchmaking` (7 days): search → teleport | 3,563 → 85% |

Duel players finish their match far more often than Arena players reach an end. They chose to queue, so this is not a clean comparison, but it is the strongest hint in the data that the draft-every-round duel holds people better than drop-in FFA. The old duel-first first session (`Onboarding_v3`) took 42% of new saves to a second match; the Arena-first session takes 8–12% (different match lengths and definitions, so direction only).

## Errors and performance (last day, all versions)

2,081 errors and warnings (−43.9%).

| Count | Signature | Read |
|---:|---|---|
| 1,204 | Server: Failed to load animation (sanitized ID) | **One spike** in the 7:30 p.m. Dec 2 half-hour, near zero otherwise. All 113 config clips and 27 place animations are group- or Roblox-owned and load in Studio. `Simulation/Poses` already backs off a failed load. An asset-fetch outage on one server, not a code leak. |
| 155 | Remote event discarded | Was 865. Still no remote name logged. |
| 127+22+5+2 | `[MovementGuard] lobby corrections` | Per-server per-minute counts. |
| 122 / 35 / 14 | PBR / mesh / HSR "could not fetch" | Roblox CDN, client. |
| 105 | `Player:Move` with no character | Was 2,585. Fixed by the release. |
| 53+25+8+2+2 | Sound load failures | Network. |

Performance (last day): crash rate 0.16% (1 crash), 1 phone out-of-memory exit, client memory 0.875 GB, P10 FPS 34, session time by place 2.8 min (half-hourly average, small numbers). Nothing here explains the retention.

**Release note:** Activity History shows no "Servers were shut down" after the Dec 2 publish, which the release checklist asked for because of the v4 save schema. By now the old servers have drained; check one returning player's save looks right.

## Recommendation

**Keep Draft Duels running, but don't put major resources into it.** It has had ~8,500 new players and D1 has never come near the shooter median. Home sending players now doesn't change what happens after they arrive. Matches the [portfolio plan](Game%20Plan.md): light work on DD, main effort elsewhere.

Spend at most a few days on two cheap bets, then decide:

1. **Get new players to a match end inside their first 3 minutes.** 80% never see an end (rewards, vote, next match all live there). Options: the first Arena match for a new player is short (e.g. 3 min or first to N kills), or they join a match that is near its end, plus the first-minute goal from the [Dec 2 review](Second%20Analyst%20Review%202026-12-02.md#6-three-next-tests-ranked-by-expected-player-impact).
2. **Put the draft duel in front of players earlier.** After the first Arena match end, offer "1v1 Draft Duel" as the main button (duel matches are finished 71% of the time). Track it with `DuelQueued` field 1.

**Kill criterion:** if a cohort of 500+ new players after those two changes doesn't reach about **6% D1** and **8 min** average playtime, park DD (keep servers up, stop development) and move fully to the next game.

Not worth doing now: more A/B arms, new maps, price changes, more ads.
