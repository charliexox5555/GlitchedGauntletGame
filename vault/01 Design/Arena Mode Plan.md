# Arena Mode Plan (PROPOSED 2026-11-30, not built, not locked)

Owner's idea: a drop-in main game reached by a portal where the Duels area is; modes (free-for-all first, team deathmatch later) and maps chosen at the match's start; bots keep it full; your own gun and skins; a new power every round, building up; duels stay (queue lower in the PLAY menu, and click a player to challenge them); tasks and the name change later ("Draft Arena"). Why: [Deep Dive 2026-11-30](../05%20Production/Deep%20Dive%202026-11-30.md).

## The match (free-for-all)
- **10 fighters**, bots give up their seat to each person who joins. Everyone in the server plays the same match. Join and leave at any time; leaving costs nothing.
- **Six rounds of 60 s, no stop between them** (the fight never freezes: 65% of mid-match quits came while nobody was fighting).
- **POWER UP at each round's start:** three cards slide in at the bottom for 6 s while you play; a key or tap takes one. Dead: the same cards are the respawn screen (2.5 s). No pick: the first card.

| Round | Everyone gets |
|---|---|
| 1, 2, 3 | a new power (Q, E, T) |
| 4, 5 | an upgrade (level 2, then 3, A or B) |
| 6 GLITCH ROUND | one power Glitched, eliminations count double |

- Powers by **round, not by kills**: a losing player builds as fast as a winning one. Bottom third: one Glitched card early (round 4).
- Score = eliminations + half for assists. Most points at the end wins; first place wears a crown everyone sees. Respawn 2.5 s, away from enemies, 1.5 s spawn shield that ends when you shoot.
- 8 s results, the next map, straight on. About 7 minutes a match.

## Guns
Your own: the Locker's primary, sidearm and knife, with skins. Shop, skins and gun levels keep their worth. Rotating weapons and gun game are later modes.

## Getting in
- **PLAY:** a big JOIN ARENA first; duels below it (scroll), as the owner says. **Portal** in place of the Duels bays: walk in. Both start at once, in this server: no queue, no teleport, no vote before the first fight.
- **Mode and map:** voted in the 8 s results screen (two choices), never while someone waits to play.
- **Duels:** queue tiles, and click a player (body or profile card) → DUEL → accept → a pad duel in this server.
- **New players:** the training stays. **Half of them go straight into the arena** with the same cues there, half get the practice first (by UserId), and the funnel decides.

## Maps
Start on what is the right size: BigArena (282 x 236), Dockyard (204 x 234), Canyon Outpost (234 x 286), Foundry4 (191 x 260). Too small: Arena, Pier. Needs about 12 spread spawns per map (they have 5 a side at two ends). Bigger new maps only after the mode is fun; concept first.

## How it is built
- `ArenaService`, a new MatchKit service with its own loop, the way `LessonService` runs without MatchService: own service list in MatchHost, players added and removed while it runs (`Context.addPlayer` / `removePlayer`).
- One TeamId per fighter (`Mods/Teams` already treats different ids as enemies). Two-team code to check: BotService, highlights, spectate, score bar, ModService's team by join order.
- DraftService deals everybody at once: needs one player at a time (`deal` exists inside it).
- Spawn picking, the round clock, the scoreboard and the card strip are new. Progress: one report per arena match (`ProgressionService.report`), gun kills as now.
- Server load: 10 fighters with up to 9 bots, beside duels. Measure before more.

## Order
1. **First playable** (Studio switch, duels untouched): free-for-all on BigArena, bots, respawn, rounds, card strip, score, results, again. Done when a match runs start to end with two clients joining and leaving, on PC and phone size, and the owner has played it. Owner decides: one more match, or stop.
2. Portal, JOIN ARENA, the new-player split, funnel events, three more maps. Publish.
3. Team deathmatch, the vote, click to duel.
4. Tasks, name and tile together, bigger maps, arcade server.

## Open
- The name: working title Draft Arena. Change it with the tile in step 4, one change judged at a time on Home PTR.
- 3v3 queue: hide while few play?
