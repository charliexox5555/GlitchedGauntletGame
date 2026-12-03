# First Session

> **2026-12-03 (owner): duels first again.** A new save goes straight into the Beginner 2v2 search on arrival: no practice lane, no arena first, no PLAY press needed (PLAY still queues Beginner with one press if the search was cancelled). [Duel First](../05%20Production/Playtests/2026-12-03%20Duel%20First.md)

What a brand-new player meets, in order (owner's approved direction 2026-11-29: [Claude Handoff](../05%20Production/Claude%20Handoff%20-%20First%20Session%20and%20Beginner%20Duels%202026-11-29.md)). Replaces the auto-queue, the bot-only first match, the hidden round 1 and NEXT MATCH of [First Ten Minutes](First%20Ten%20Minutes.md) §13. Built 2026-11-29, published 2026-11-30. Tests: [First Session playtest](../05%20Production/Playtests/2026-11-29%20First%20Session.md).

Join → practice lane → lobby, PLAY → Beginner 2v2 (real people first) → results, CONTINUE → lobby, first gun → full mode menu.

## 1. The practice lane

A private match instance in the lobby server (`MatchHost.startLesson`), one per learner, so several can be in there at once and nobody in the lobby is hit. It runs the real guns, hits, draft card, Frost and HUD code and **none** of the match loop: no StatsService, MatchEndService or ProgressionService, so nothing is scored, paid, saved or counted for tasks.

Four short rounds, about a minute (owner 2026-11-29: show several powers, a movement one and a Glitched one):

| Round | Steps | Moves on when |
|---|---|---|
| 1 | HIT THE TARGET · Frost card · SLOW THE RIVAL · TAKE THEM DOWN | a gun hit; the card; the rival slowed; the rival down → ROUND WON "Every round you pick a new power" |
| 2 | Dash or Updraft (two cards) · use it | the power was used → NICE MOVE |
| 3 | Molly card · BURN THE RIVAL · TAKE THEM DOWN | the rival burning; the rival down → ROUND WON "Now turn a power Glitched" |
| 4 | Freeze Frame or Fork Fire (Glitched Frost / Molly) · use it · FINISH THE DUEL | frozen or burning; the rival down → DUEL WON, 2.4 s, the lobby |

A missed throw comes straight back with a ring under the rival. Each pick puts the learner back on the spawn (a Dash ends next to the rival and their own freeze would catch them). Nothing hurts the learner. The first look is level (a phone came out of the lobby looking at the floor).

- **Who:** only a save that did not exist before this build (`onb.lesson = "new"`, set when the first load finds nothing). Older saves have no field and are never sent there. `"done"` / `"skip"` are written once; leaving part way starts it again next join. If it can't start or the body never arrives (40 s) the player is in the lobby with PLAY.
- **Starts behind the loading screen**, so a new player never sees the lobby first. SKIP at any time (a button on touch; L or D-pad left with a locked mouse or a controller: the Range's leave control). Replay: the PRACTICE console in the Range (walk in, `LessonEntry`), which saves nothing.
- **The rival** (`BotService.setPassive`) is the range's training bot: the standard body every fighter has (so its arms, gun hold and run are right) in one blue, no face. It never shoots, can't go down before its step, lights up while Frost slows it and **stops dead while frozen** (`Brain.act`, every bot).
- **Rival starts 11° right of the first view.** Straight ahead, a phone's AUTO SHOOT landed the first hit before the player touched anything.
- **The back wall is 10 studs behind the rival** (Frost's burst is 11): a level or long throw bounces back and still slows them.
- The pips and the words sit at the very top of the screen (no score bar here), beside Roblox's buttons.
- Words follow touch / keyboard / controller and the player's bindings. Numbers: `Config/Lesson`. Service: `Services/LessonService`. Screen: `Controllers/LessonController`, `UI.Match.Lesson`, and the match's own band. Geometry: `ServerStorage.Maps.PracticeLane`, built by `tools/studio/BuildPracticeLane.luau` from the Arena's own parts (5-stud module, two greys; 16 parts, no overlaps).

## 2. Back in the lobby: PLAY

One cue: the PLAY bubble "Play Beginner 2v2". The player presses it; nothing queues them on arrival any more (`AUTO_QUEUE_BELOW`, `LAUNCH_AT_ONCE` are gone). PLAY goes straight to Beginner only before the first match (`PLAY_SHORTCUT_BELOW` = 1).

## 3. Beginner 2v2: real people first

- The same cross-server queue as every mode. Four start at once; two solos go one a side; a party stays together (two solos and a party of two are a full 2 v 2: `Matchmaker.packFull`); three are 2 v 1 + a bot; a lone player starts with bots once the oldest ticket has waited **4 s** (`Lobby/Config` beginner `fillAfter`; 10 s for a day lost 12.5%, [2026-11-30](../05%20Production/Playtests/2026-11-30%20Loading%20and%20Funnel.md)).
- **Nothing ever says who is a bot** (owner 2026-11-29, again: "you should never know that you're playing a bot"): plain names, LV, a face on the score bar, no countdown. The practice lane's rival is the one exception, it may look like a training dummy.
- **A regular match** (owner 2026-11-29): first to 5, the normal draft and timings, **always on the Arena, no map vote** (`Config/Match MAP_BY_MODE`). Picks need **LOCK IN** everywhere, practice too (a card click only selects; the pointer moves from the card to the button). Bots start at Rookie and climb with the player, up to Easy (2) in the first matches. No script any more (`Config/Onboarding SCRIPT` is empty). Enemies stay outlined red and bots stay easy.
- A round counts as human-opposed only if a real player on the other side has their fighter on their own screen when it goes live (`MatchHumans` event, "1v1" = one human each side).

## 4. After the first match

Results show one gold button, CONTINUE, to the lobby (the server sends a first-timer there whatever their client asks; with one in the match there is no rematch). **Spotlight guide** (`Controllers/GuideController`, `Util/Spotlight`; any device): everything darkens except a gold box that closes in on one control, with a line beside it: Locker button → the unlock card (price, UNLOCK, KEEP HAVOC) → the gun in the loadout → the X → PLAY. It only points; tapping the dark part ends that step. It ends when a gun is bought or kept, or the second match is played. Nobody short on coins or already owning a gun sees it. The free SURGE pack gets the same: Backpack button → the pack → OPEN; the reveal says NEW POWER · IN YOUR DECK. PLAY now opens the whole menu. Until everyone real in the match has 3 matches there is no map vote (`STARTER_MAPS`). The SURGE pack and Backpack stay at two completed matches.

## 5. The chosen gun from round 1 (every mode)

`Config/Loadout SECONDARY_ROUNDS` = 0, `Config/Match PHASES` = one phase (Loadout, flat 50 shield): the equipped primary is in hand at GO in every round, the equipped secondary and knife one switch away, bots the same. Kills are credited to the gun that made them, not the gun in hand when the shot lands (`Weapon/Damage` → `StatsService`), which is what `roo2_bothGuns` and `due3_secondary` count; a power's kill counts for neither.

## 6. Measuring it

`Onboarding_v4`: [Onboarding Funnel v4](../04%20Tech/Onboarding%20Funnel%20v4.md). First number to compare after publishing: first real match finished per new join.
