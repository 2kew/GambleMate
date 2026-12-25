# Gamble Mate — Synchronized Party & Raid Gambling for Every Version of WoW

Play six synchronized games with your party or raid, with 3D character models, Table Bank escrow and guild statistics. You review and accept every trade manually. The addon sends no public chat messages.

![Gamble Mate Main Table & Raid Lobby](https://raw.githubusercontent.com/2kew/GambleMate/main/docs/screenshots/gamblemate_home.png)

---

## 6 Synchronized PvP Games

### 1. 3D Raid Tug of War *(New in v2.3!)*
Split into **Team Crimson vs. Team Azure** (strict even teams, from **1v1 up to 20v20**) with live 3D character models lining up on both sides of the rope. When the `3... 2... 1... GO!` countdown drops, alternate **`A`** and **`D`** (or click the pull buttons) as fast as you can to drag the enemy team into the pit!
- Includes a floating, **Details!-style Tug Meter** docked alongside the table showing live ranked class-colored bars, team pips, and toggleable **PPS / PPM** pull speeds — plus an MVP puller callout at payout.

![3D Raid Tug of War](https://raw.githubusercontent.com/2kew/GambleMate/main/docs/screenshots/gamblemate_tug.png)

### 2. 3D Battle Arena
Watch iconic Azeroth champions (*Hogger vs. Murloc*, *Nefarian vs. Onyxia*, *Baron Geddon vs. Patchwerk*, *Thrall vs. Bolvar*, *Kel'Thuzad vs. Jaina*) clash inside a unified 3D arena with real Classic combat animations, spell effects, and **authentic Classic WoW spell, weapon, parry, and creature sound effects** across all 30 skills. Supports up to **40-man** parimutuel side-backing with live Tote odds.

![3D Battle Arena — Baron Geddon vs. Patchwerk](https://raw.githubusercontent.com/2kew/GambleMate/main/docs/screenshots/gamblemate_arena.png)

### 3. 3D Mount Derby
Up to 6 racing lanes with color-matched lane silks, funny custom mount names, and 3D galloping mounts featuring mid-race surges (`NITRO!`) and stumbles (`TRIPPED!`). Unlimited trackside **Rail Bettors** can back any mount in a shared parimutuel Derby pot.

![3D Mount Derby — Lobby & Side Betting](https://raw.githubusercontent.com/2kew/GambleMate/main/docs/screenshots/gamblemate_mount1.png)

![3D Mount Derby — Live 3D Race](https://raw.githubusercontent.com/2kew/GambleMate/main/docs/screenshots/gamblemate_mount2.png)

### 4. High Roll (Simultaneous 40-Man)
Roll together with `/roll 1-1000`. The highest roll wins the pot, with a 3D character spotlight and animated dice. In both dice games, normal rolls use Blizzard's `/roll`. A host can resolve a missing roll locally. The table labels these outcomes **Host roll**.

![High Roll — 3D Character Spotlight & Tumbling Dice](https://raw.githubusercontent.com/2kew/GambleMate/main/docs/screenshots/gamblemate_highroll.png)

### 5. Deathroll
Up to eight active rollers play **Last Man Standing** or **Sudden Death**. The winning rollers and their rail backers split one shared pot after rake.

### 6. Texas Hold'em (5-Man)
Up to five seated players receive private hole cards. Only live hands at showdown are revealed to the group. All-in players can win the main pot and any side pots covered by their contributions. A winning rail bet shares the rail pool plus 20% of the main pot. Uncalled chips are returned without rake.

![Texas Hold'em (5-Man) — Flop & Rail Side Betting](https://raw.githubusercontent.com/2kew/GambleMate/main/docs/screenshots/gamblemate_poker.png)

---

## Key Features

- **Unified Lobby Loop (`Lobby -> Playing -> Payout -> Lobby`)** — Clean round transitions with **Lock Bet**, **Sit Out**, Host **Force Start**, clickable **`+ Open Seat`** slots, and live parimutuel Tote odds.
- **Ledger**
  - **Summary** shows lifetime totals and an equity curve for the last 150 rounds. Hover over a sample to see the corresponding round and result.
  - **Guild:** Automatically syncs stats across guildmates running Gamble Mate — click any teammate to inspect their full Summary and P/L Graph.
  - **Host Book:** Dedicated persistent ledger tracking **Escrow Owed**, **Players Owed**, **Free Gold**, and a full **Host Journal** with 1-click **Cash Out Next**.
- **Table Bank and Trade Helper** — Lock your bet each round. Force Start includes only confirmed bets. A change to the stakes or rules clears confirmations. Reloading or leaving the group as host refunds unfinished wagers to the Bank.
- **Gold trades** — Use the deposit or cash-out buttons to set the expected amount. For a player-initiated trade, the host clicks **Bank** on the helper after checking the gold offer. Both sides still accept manually. Only matching one-way gold transfers are recorded. A withdrawal never fills your outgoing gold box. If your version of WoW blocks addons from entering trade gold, type the amount shown above the trade window.
- **Overlapping trades** — If you see **Verify transfer**, check the gold exchanged and the Host Journal before trading again. When two trades overlap and the addon cannot tell which one completed, it leaves the disputed balances unchanged.
- **Stealth Mode & Hide/Pause on Combat *(New in v2.4!)*** — Toggle **Stealth mode** (`/gmate stealth`) to mute all Party/Raid chat messages while syncing silently over addon channels, and **Hide & pause on combat** (`/gmate combat`) to auto-hide windows and sync-pause active games whenever you or a party/raid member pulls — then automatically restore and resume when combat clears!
- **4-, 10-, 20-, & 40-Man Solo Simulator (`SIM`)** — Test every game solo in both **Host Mode** and **Player Mode** with simulated raid bots before raid night.
- **Raid-Friendly & Zero Spam** — Syncs quietly over throttled addon channels and never spams Say, Yell, Trade, or Whisper.

---

## Slash Commands

- `/gmate` *(or `/gamble`, `/gamblemate`)* — Toggle the main gambling table
- `/gmate simplayer [4|10|20|40]` — Switch to the simulated player role. Use `/gmate sim` to switch back to host.
- `/gmate stats` — Open the Ledger (History, Summary & P/L Graph, Guild Leaderboard, Host Book)
- `/gmate sim [4|10|20|40]` — Toggle Solo Simulator Mode (4-, 10-, 20-, or 40-man raid)
- `/gmate host` — Open table and claim Host
- `/gmate sync` — Ping your party/raid for Gamble Mate users
- `/gmate pay` — Open trade with the next player needing deposit or cash-out
- `/gmate post` — Post the current summary to Party/Raid chat
- `/gmate stealth` — Toggle Stealth Mode (blocks all Party/Raid chat messages)
- `/gmate combat` — Toggle Hide & Pause on Combat
- `/gmate resume` — Force-resume table if stuck paused in combat

---

## Installation
**Update the whole party or raid together.** Players on older versions may be unable to lock a bet after changing seats or sides.

One download supports every current WoW client. Extract the `GambleMate` folder directly into the AddOns directory for the version you play:

| Version | Folder |
| --- | --- |
| Retail (Midnight 12.1.7) | `<WoW>\_retail_\Interface\AddOns\GambleMate` |
| Mists of Pandaria Classic (5.5.4) | `<WoW>\_classic_\Interface\AddOns\GambleMate` |
| Titan Reforged (3.80.2, China) | `<WoW>\_classic_titan_\Interface\AddOns\GambleMate` |
| Burning Crusade Classic Anniversary (2.5.6) | `<WoW>\_anniversary_\Interface\AddOns\GambleMate` |
| WoW Forever (1.60.1) | `<WoW>\_forever_\Interface\AddOns\GambleMate` |
| Classic Era, Hardcore & Season of Discovery (1.15.9) | `<WoW>\_classic_era_\Interface\AddOns\GambleMate` |

Everyone at a table must be playing the same version of WoW.

## Open Source & Contributing
Run `lua5.1 tests/regression.lua` and each `tests/compat_*.lua` file from the repository root before packaging.

Gamble Mate is open source under the **MIT License** (see `LICENSE`). Issues, bug reports, and pull requests are welcome!
