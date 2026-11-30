# UI Notification Tray

Owner 2026-11-29: say where a gain came from, thinner, stack three or four, right size on every device, no second tray. Code: `Shared/RewardToast` (replaced the 72 px banner of 2026-11-28 and the lobby's old message plate).

- **Row:** dark plate (radius 6), 3 px colour strip, icon, the gain in bold gold (`+50 Coins`), then its source in grey (`Season Pass`). Fits its words. Messages ("Not enough coins") are the same row without an icon: red error, green success, cyan info.
- **Sizes (px):** height 25 phone, 32 tablet, 34 desktop, 42 console. At most 3 rows on a phone, 4 elsewhere, at most 45% of the screen wide. Under the top bar, over menus (DisplayOrder 36), under MATCH FOUND.
- **Stack:** newest at the bottom, 0.14 s apart, 3.4 s each; the rest slide up. The same thing from the same place adds up in its row. Full: the oldest leaves early.
- **In a fight** rewards wait for the results screen; messages are dropped.

## Where a gain came from
`PlayerDataService.transact(..., source)` → remote `RewardEvent` (server → that client) → `RewardToastController`. The words are in `Config/RewardSources`. **`silent` sources show no row** because their own screen already does:

| Source | Row? | Shown instead by |
|---|---|---|
| Season Pass claim, Group gift, gift from the team | yes | |
| Task | yes, its own rows with the task's words (`TaskPanel`) | |
| Match pay, level rewards | no | the results screen |
| Daily login, Shop and Robux buys | no | the YOU GOT popup |
| Case / pack opening | no | the opening |
| Locker unlock | no | the chains breaking |

New code that pays something: pass a source. With none, the row still shows but without "where from".
