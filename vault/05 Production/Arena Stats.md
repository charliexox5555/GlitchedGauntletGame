# Arena stats (2026-12-01)

What the arena sends to Roblox Analytics, what each number means, and which view answers which question. Code: `LobbyServer/Telemetry` (funnels, events), `Server/Services/ArenaStats` (what the arena tells it). Server only, live only (Studio prints them with the Workspace attribute `TelemetryLog` = true). Brief: [Arena Release Build](../01%20Design/Arena%20Release%20Build.md) §6.

## Two fields on every event
- **Field 3: the side** (`practice` / `straight`), for a save put on one, for good. Empty: a save from before the test, or the test is off.
- **Field 2: what they are playing** (`ffa <map>`, `tdm <map>`; `duel` in a duel; empty in the lobby).

An old event that already used its second or third field keeps it (MapPlayed, MatchLeft, the FS4 events), nothing was renamed. Field 1 is the event's own short detail.

## Funnels
| Funnel | One session is | Steps |
|---|---|---|
| `Arena_v1` | a player, their first time | joined the server, put on a side, arena offered, in the arena, first pick, first fight, first kill, first death, respawned, first match end, voted, second match, third match |
| `FirstArena_v1` | a new save on either side | from "put on a side" to the third match: **compare the two sides here** (filter field 3) |
| `OnboardingPractice_v1`, `OnboardingStraight_v1` | a new save of that side | that path's own steps, then the same |
| `ArenaMatch_v1`, `TeamMatch_v1` | one match of one player | in, 1 minute of live play, 3 minutes of live play, end, voted, next match |
| `Onboarding_v4` and older | as before | unchanged (the arena's first match end is its "saved", label `arena`) |

The per-match minute steps use the player's accumulated live time. Time outside the arena pauses the count, and rejoining the same match resumes it.

**Roblox shows a skipped step as passed.** Somebody who dies before their first kill never sends "first kill", and the funnel counts it as done. So each first is an event too: **`AR <step>`** (value: seconds since they joined; new saves on a side only). Count those for what really happened: `AR in`, `AR pick`, `AR fight`, `AR kill`, `AR death`, `AR respawn`, `AR end`, `AR voted`, `AR second`, `AR third`.

## Explore events
| Event | Value | Field 1 |
|---|---|---|
| `PutOnSide` | 1 | the side |
| `ArenaMatchEnd` | kills | place and the stage they joined at: `p1 s1`, `p2`, `p3`, `top` (top half), `low`; team match `won` / `lost` |
| `ArenaQuit` | seconds played | stage, alive or dead, why: `s3 dead left` (`left`, `idle`, `duel`, `server` = left the game) |
| `MatchMinutes` | minutes played | `people` / `bots` (whether another real person was in it) |
| `PowerPicked` | level | the power |
| `PowerUsed` | 1 | the power (its first use in a match) |
| `OwedPicksLeft` | picks never taken | |
| `SpawnDeath` | 1 | stage (eliminated within 3 s of coming back) |
| `Multi` | kills in a row | `x2` to `x5` |
| `KnifeKill`, `Fall` | 1 | stage |
| `MapVote` | 1 | mode and map; field 2 `played` (had played the last match) or `lobby` |
| `MapPlayed` | people in it | map |
| `Reward` | amount | `coins` / `xp` (one payment; a leaver's and a finisher's are the same event) |
| `StreakSaved` | price | `coins` |
| `DuelQueued` | 1 | mode and where from: `1v1 lobby`, `1v1 arena` |
| `PlayMenu` | 1 | what was pressed: `join`, `1v1`, `2v2`, `3v3`, `beginner` |
| `PortalEntered` | 1 | `live` / `vote` |
| `SessionMinutes` | 3, 5, 10, 20 | this visit reached that minute |
| `Return` | 1, 3, 7 | came back on D1 / D3 / D7 after they were put on their side |
| `WeekSession` | which visit | the day of the first week it was on |

### After the first match: what the two sides are compared on
`NP <step>`, only for a save on a side, at the same moments on both, guide or not. Value: seconds since the last of these; field 1 what it was about. Each once a visit: `NP bonus` (coins), `NP locker`, `NP gunPage` (a gun they don't own), `NP gunBought` and `NP gunEquipped` (which), `NP pack`, `NP backpack`, `NP packOpen` (the power), `NP power` (that power picked in a match); `NP next` is the next arena match started, field 1 the step before it.

Guides, the practice side only and in no shared funnel: `GD shown`, `GD followed`, `GD skipped`. **This test says which whole path is better, not whether the training or the guiding made the difference.**

## Which view answers what
| Question | Where |
|---|---|
| Which first session is better? | `FirstArena_v1` by field 3; `SessionMinutes` and `Return` by field 3; `AR kill`, `AR end`, `AR third` by field 3, each divided by `PutOnSide` of that side |
| Does anybody stay for the next match? | `ArenaMatch_v1` / `TeamMatch_v1`, step 4 to 6 |
| Where do people leave? | `ArenaQuit` by field 1; `MatchMinutes` |
| Are powers reaching people? | `OwedPicksLeft` average and share above 0; `PowerPicked` per match |
| Spawn kills (aim under 3% of deaths) | `SpawnDeath` against the deaths in `ArenaMatchEnd` sessions, by field 2 |
| Dying on purpose, falls | `Fall` by map |
| Which maps and modes? | `MapVote` against what was offered, `MapPlayed`, `ArenaQuit` by field 2 |
| Are duels forgotten? | `DuelQueued` and `PlayMenu` by field 1; the old duel events |
| Is the pay right? | `Reward` sums per player and day |

**When the A/B is read:** 300 on each side **and** 7 days, on first-day minutes and D1; the rest explains why ([plan](../01%20Design/Arena%20Mode%20Plan.md) §9). Until then change neither path.
