# Onboarding Funnel v4

The [First Session](../01%20Design/First%20Session.md) flow as a funnel (2026-11-29, **not live**). [v3](Onboarding%20Funnel%20v3.md) keeps sending beside it so the two can be compared; v3's round steps no longer have a hidden round 1.

- **Code:** `LobbyServer/Telemetry` `firstSession(player, id, label?, matches?)`. Funnel name `Onboarding_v4`, one session per player (UserId). Cohort: a brand-new save (`onb.analytics`) with fewer than 3 matches at load, as v3.
- **Fields:** 1 the step's label, 2 device, 3 place version (`v1525`).
- **Actual outcomes:** Roblox shows a skipped step as passed. Every step and branch that really happened is also a custom event **`FS4 <id>`** with the seconds since joining as its value: count those, not the funnel bars, for skips and declines.
- Studio: Workspace `TelemetryLog = true` prints every step (nothing is sent).

| # | id | Sent by | Label |
|---|---|---|---|
| 1 | join | save loaded | friend / teleport / link / direct |
| 2 | lane | practice instance started | |
| 3 | control | the learner's own screen shows the first cue, nothing over it | |
| 4 | hit | confirmed gun hit | |
| 5 | pick | Frost locked in and equipped | |
| 6 | power | Frost slowed the rival | |
| 7 | lesson | the lane ended | done / skip / failed |
| 8 | play | Beginner search started | |
| 9 | found | match found | |
| 10 | arrived | match server reached | |
| 11 | live | round 1 live | real people "mine v theirs": 1v1 = a human opponent, 1v0 = bots |
| 12 | saved | first match saved | |
| 13 | back | in the lobby again | |
| 14 | offer | first gun offer on screen | |
| 15 | gun | choice | unlock / keep |
| 16 | equip | new gun in its slot | gun id |
| 17 | live2 | second match's round 1 live | as 11 |
| 18 | saved2 | second match saved | |

Branches, events only: `skip` (lane), `keep` (gun), `cancelled` (search), `failed` (launch).

For every player in every match: `MatchHumans` (value = real people live in round 1, label "mode mine v theirs"), next to the existing `Queue wait seconds` (median / p90) and `Queue cancelled`.

**Reading it:** first real match finished per new join = `FS4 saved` ÷ `FS4 join`. Then 3- and 5-minute survival, `FS4 live` time, second match starts (`live2`), D1 once mature.
