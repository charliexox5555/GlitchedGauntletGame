# Onboarding Funnel v4

> **Retired 2026-12-03.** It describes the Nov 29 duel-first session. Since the arena-first session, "Ready to fire" counts straight-in players as lost and "First move in lobby" counts practice players walked into the Arena. Use `FirstArena_v2`, `OnboardingPractice_v1` and `OnboardingStraight_v1`. The steps still log as `FirstSessionStep` events. [Why](../05%20Production/Analytics%20Review%202026-12-03.md#onboarding_v4-is-measuring-a-flow-that-no-longer-exists)

The [First Session](../01%20Design/First%20Session.md) flow as a funnel (2026-11-29, **not live**). [v3](Onboarding%20Funnel%20v3.md) keeps sending beside it so the two can be compared; v3's round steps no longer have a hidden round 1.

- **Code:** `LobbyServer/Telemetry` `firstSession(player, id, label?, matches?)`. Funnel name `Onboarding_v4`, one session per player (UserId). Cohort: a brand-new save (`onb.analytics`) with fewer than 3 matches at load, as v3.
- **Fields:** 1 the step's label, 2 device, 3 place version (`v1525`).
- **Actual outcomes:** Roblox shows a skipped step as passed. Every step (except the rounds after round 1) and branch that really happened is also a custom event **`FS4 <id>`** with the seconds since joining as its value: count those, not the funnel bars, for skips and declines.
- Studio: Workspace `TelemetryLog = true` prints every step (nothing is sent).

| # | id | Sent by | Label |
|---|---|---|---|
| 1 | join | save loaded | friend / teleport / link / direct |
| 2 | lane | practice instance started |  |
| 3 | loaded | loading screen closed on their screen |  |
| 4 | control | the learner's own screen shows the first cue, nothing over it |  |
| 5 | hit | confirmed gun hit |  |
| 6 | pick | Frost locked in and equipped |  |
| 7 | power | Frost slowed the rival |  |
| 8 | dash | movement power used | |
| 9 | burn | third power burned the rival | |
| 10 | glitch | Glitched power landed | |
| 11 | lesson | the lane ended | done / skip / failed |
| 12 | lobby | sent to the lobby from the lane |  |
| 13 | moved | first walk or jump in the lobby |  |
| 14 | play | Beginner search started |  |
| 15 | found | match found |  |
| 16 | arrived | match server reached |  |
| 17 | live | M1 R1 live | real people "mine v theirs": 1v1 = a human opponent, 1v0 = none |
| 18 | r1done | M1 R1 done | funnel only |
| 19 | r2live | M1 R2 live | funnel only |
| 20 | r2done | M1 R2 done | funnel only |
| 21 | r3live | M1 R3 live | funnel only |
| 22 | r3done | M1 R3 done | funnel only |
| 23 | r4live | M1 R4 live | funnel only |
| 24 | r4done | M1 R4 done | funnel only |
| 25 | r5live | M1 R5 live | funnel only |
| 26 | r5done | M1 R5 done | funnel only |
| 27 | r6live | M1 R6 live | funnel only |
| 28 | r6done | M1 R6 done | funnel only |
| 29 | r7live | M1 R7 live | funnel only |
| 30 | r7done | M1 R7 done | funnel only |
| 31 | r8live | M1 R8 live | funnel only |
| 32 | r8done | M1 R8 done | funnel only |
| 33 | r9live | M1 R9 live | funnel only |
| 34 | r9done | M1 R9 done | funnel only |
| 35 | saved | first match saved | won / lost |
| 36 | back | in the lobby again |  |
| 37 | offer | first gun offer on screen |  |
| 38 | locker | Locker opened from it |  |
| 39 | gun | choice | unlock / keep |
| 40 | equip | new gun in its slot | gun id |
| 41 | play2 | second match queued | mode |
| 42 | live2 | second match's round 1 live | as live |
| 43 | saved2 | second match saved |  |
| 44 | back2 | lobby after match 2 |  |
| 45 | pack | free SURGE pack opened |  |
| 46 | play3 | third match queued | mode |
| 47 | live3 | third match's round 1 live | as live |

Branches, events only: `skip` (lane), `keep` (gun), `cancelled` (search), `failed` (launch).

For every player in every match: `MatchHumans` (value = real people live in round 1, label "mode mine v theirs"), next to the existing `Queue wait seconds` (median / p90) and `Queue cancelled`.

**Reading it:** first real match finished per new join = `FS4 saved` ÷ `FS4 join`. Then 3- and 5-minute survival, `FS4 live` time, second match starts (`live2`), D1 once mature.
