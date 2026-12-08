# Gamble Mate — Synchronized Party & Raid Gambling for WoW Classic & WoW Forever

Turn raid downtime, trash pulls, and city hangouts into a full synchronized casino — built from the ground up for **5-man parties up to 40-man raids**, with live **3D models**, **Table Bank escrow**, **cross-guild stat tracking**, and **100% Blizzard ToS compliance**.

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
Classic `/roll 1-1000` showdown where the entire raid rolls at once — upgraded with a **3D Character Spotlight & tumbling 3D dice animations** as players throw their rolls across the felt.

![High Roll — 3D Character Spotlight & Tumbling Dice](https://raw.githubusercontent.com/2kew/GambleMate/main/docs/screenshots/gamblemate_highroll.png)

### 5. Deathroll
Up to 8 active rollers (**Last Man Standing** or **Sudden Death**) powered by genuine Blizzard `/roll` results, featuring **3D Character & tumbling dice animations**, pulsing `"YOUR TURN TO ROLL!"` turn alerts, and a **Rail Side-Pot** so the rest of the raid can bet behind their favorite roller.

### 6. Texas Hold'em (5-Man)
A tight 5-seat party ring with **true private hole cards** (never exposed over the wire until showdown), Flop/Turn/River betting, custom bet/raise sizing, optional dealer-only host mode, and a **Rail Side-Pot** (+20% Main Pot bonus).

![Texas Hold'em (5-Man) — Flop & Rail Side Betting](https://raw.githubusercontent.com/2kew/GambleMate/main/docs/screenshots/gamblemate_poker.png)

---

## Key Features

- **Unified Lobby Loop (`Lobby -> Playing -> Payout -> Lobby`)** — Clean round transitions with **Lock Bet**, **Sit Out**, Host **Force Start**, clickable **`+ Open Seat`** slots, and live parimutuel Tote odds.
- **Cross-Guild Ledger Sync & Profit/Loss Graph** — 4-tab Ledger (**History**, **Summary**, **Guild**, **Host**):
  - **Summary:** Lifetime net P&L, win rates, per-game breakdown, and an interactive **Profit / Loss Equity Curve Graph** with hoverable round tooltips.
  - **Guild:** Automatically syncs stats across guildmates running Gamble Mate — click any teammate to inspect their full Summary and P/L Graph.
  - **Host Book:** Dedicated persistent ledger tracking **Escrow Owed**, **Players Owed**, **Free Gold**, and a full **Host Journal** with 1-click **Cash Out Next**.
- **Table Bank Escrow & Assisted Trade Helper** — Deposit once to play continuous rounds without trading after every game, then request a cash-out anytime. The Trade Helper docks beside Blizzard's trade frame to pre-fill and reconcile exact gold amounts — **never auto-accepts trades (100% ToS compliant)**.
- **Stealth Mode & Hide/Pause on Combat *(New in v2.4!)*** — Toggle **Stealth mode** (`/gmate stealth`) to mute all Party/Raid chat messages while syncing silently over addon channels, and **Hide & pause on combat** (`/gmate combat`) to auto-hide windows and sync-pause active games whenever you or a party/raid member pulls — then automatically restore and resume when combat clears!
- **4-, 10-, 20-, & 40-Man Solo Simulator (`SIM`)** — Test every game solo in both **Host Mode** and **Player Mode** with simulated raid bots before raid night.
- **Raid-Friendly & Zero Spam** — Syncs quietly over throttled addon channels and never spams Say, Yell, Trade, or Whisper.

---

## Slash Commands

- `/gmate` *(or `/gamble`, `/gamblemate`)* — Toggle the main gambling table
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
Extract the `GambleMate` folder directly into your WoW AddOns directory:
- **WoW Classic Era:** `<WoW>\_classic_era_\Interface\AddOns\GambleMate`
- **WoW Forever:** `<WoW>\_forever_\Interface\AddOns\GambleMate`

## Open Source & Contributing
Gamble Mate is open source under the **MIT License** (see `LICENSE`). Issues, bug reports, and pull requests are welcome!
