# Card game prototype

## What this is
A poker-hand incremental card game with a silly, Munchkin-style tone. Small team: Kai (rules, economy, Python prototype), Dylan (Godot build, later), Paolo (art). First goal is a simple playable Python prototype, later ported to Godot.

## Core loop (current design)
- Heads-up Texas Hold'em against the AI. Each poker game uses a fresh 52-card deck: 2 hole cards each (enemy's hidden), then flop (3), turn (1), river (1) on the table.
- Deployment: each boss starts with a 355-point pool (`rules.STARTING_POOL`: 3 Gnomes + 2 Archers + 1 Phoenix) and the troop shop open before any cards are dealt. The boss gets the same pool and shops at the same time.
- 4 betting rounds per poker game (pre-flop, flop, turn, river). Blinds 5/10. Bet buttons: min (10 pre-flop/flop, 20 turn/river), half pot, pot, all-in; max one bet + one raise per round. You start with 800 chips; boss 1 has 800, +200 per later boss.
- Enemy betting AI: bets by hand strength (own cards + table, discounts a scary table), calls by pot odds, bluffs half-pot/pot 8% of the time. A hurt boss folds less when it has most of the chips (folds feed your troops) and more when it's short (`poker.STUBBORN`).
- Chips and points are separate. Chips are only for betting; the pot goes to the best 7-card poker hand (or to whoever didn't fold).
- After the betting, the player clicks 1-5 cards (own + table) to build a hand, then confirms to score points. Folding = no points that game; the other player gets a small consolation (10 points). Your best-scoring cards always have a pulsing gold border.
- Points, Balatro-style: only the scoring cards count. (base + card values) x mult. Face cards 10, ace 11, numbers face value. High card = one card, value halved (1-5 pts), so it can't buy anything; a pair is the minimum for a Gnome.
- Points are spent on troops. Unspent points carry over (no decay). +5 guaranteed points every poker game, even after a fold (`rules.POINTS_PER_HAND`). Gnome costs 25. Pool, per-hand points and Gnome cost were tuned together with `python sim.py tune`.
- The enemy (the Goblin King) also scores its best hand each game and buys units with the points.
- Fight: units take turns one at a time, alternating sides (your 1st, the King's 1st, your 2nd...). Who strikes first alternates every fight. Units placed since the last fight act first on each side. Two rows: front units hit the front row, then the back row, then the hero; back units hit the back row first and never the hero. A unit's favourite target is hit first (any row) for x2.
- Beat a boss: enemy HP 0 or enemy out of chips. Then the essence shop (hero upgrades: +5% points, +10 max HP), then the next boss (more HP, more chips, a scarier colour). From boss 2 a Dwarf Shop (unit stat upgrades, essence) comes before each boss (on the Godot map). Lose: your HP 0 or you're out of chips (this wins over killing the boss in the same fight).
- Essence: rare shop currency (upgrades cost 1-5). Bosses drop 3. Enemy units killed by your units may drop 1 (Goblin 5%, Skelly 10%, Kondor 15%); fold penalties and hero retaliation never drop any.
- HP: you 50, boss 1 125 (+20% per boss). Sim: boss 1 in a median ~10 poker games (target 9-12). Numbers are placeholders.
- Balance pass (Dec 2026, sim): Phoenix 140->100, Archer HP 12->18, Goblin 15->20, boss HP 100->125. An all-Phoenix army went from 0% to ~20-30% wins; mixed armies ~98% in the sim (it has no betting, so real games are harder).

## First prototype scope
- Silly, Munchkin-style units. Each has cost, attack, HP, cooldown and row.
- Player: Gnome (cheap front line, x2 vs Goblins), Elven Archer (back row, hard-hitting single target, faster than the Skelly's wheel, x2 vs Kondor), Phoenix (front or back, rebirth chance, x2 vs Skelly). From boss 2: Turtle (monocled tank, 1 attack, 45 HP, its shell blocks one Skelly wheel hit then cracks).
- Goblin King: Inebriated Goblin (super cheap front line, 10% miss), Mr Skelly with the Wheel (back row, low AoE on the whole front row), Bulbous Kondor (support tank; every 4 rounds it bites for 18 your priciest unit in any row, or you if you have no units). While a Kondor lives it throws one Goblin per turn at the player's face (the Goblin dies), and the Skelly's wheel rolls down its back over the front row into the back row for 3x damage. From boss 2: Harpy (back row, insults a Gnome/Archer: it takes 2x damage for the rest of the fight and the next 2). The boss opens each fight with 3 Goblins, 2 Skellies and a Kondor (mirroring 3 Gnomes, 2 Archers, a Phoenix), then shops with the rest.
- Troop cost is paid once, when bought.
- Artefacts: free one-use cards in a row under the field, 1 per boss (unused ones carry over). Usable in deploy/buy phase: click the artefact, then a troop. Only one so far: Forward March! (back-row troop to the end of the front row). Add more in `artefacts.py`. You start every run with the Lens of Truth: reusable, shows all table cards still to come, recharges for 10 poker games.
- "Look for Trouble" gamble pile: only a placeholder in the layout. Planned as a comeback deck (good and bad cards).
- No map, no environments, no deck-building yet.

## Files
- `prototype/rules.py`: cards, hand scoring, showdown ranking. No print/input.
- `prototype/units.py`: unit stats, fighting, the Goblin King's shopping AI. No print/input.
- `prototype/shop.py`: essence shop and Dwarf Shop items, boss HP/chips scaling.
- `prototype/poker.py`: one Hold'em game: blinds, bet sizes, pot, enemy betting AI.
- `prototype/artefacts.py`: one-use artefact cards (name, effect, used flag).
- `prototype/sim.py`: balance sim (no betting/chips/folds, best hands, a few buying strategies; reports how often you buy nothing). Run `python sim.py` or `python sim.py tune` from `prototype/`.
- `prototype/gui.py`: Tkinter window (HP bars, table, clickable cards, troops drawn on the field). Run `python prototype/gui.py`.
- Godot port (root Godot 4.7 project): `scenes/main.tscn` + `scripts/*.gd`, one script per Python file, plus Godot-only presentation: `card_view.gd` (animated cards), `sfx.gd` (sounds, files in `assets/sounds/`), `world_map.gd` (waypoint map), `compendium.gd` (unit book), `unit_art.gd` (unit drawings), `stat_badge.gd` (chips/points badges). Matches the Python rules as of Dec 2026. See `docs/godot_port.md`. `prototype/.gdignore` keeps Godot out of the Python folder.

## How to work with me
- Feel free to write large chunks of code
- Keep the code simple and readable: plain Python, small functions, no heavy libraries.
- Ask me questions instead of guessing design decisions.
- Python (`prototype/`) is for game logic only. Visuals, sound, animation, the map: Godot only. Logic changes: Python first, then port to Godot.
- Keep responses short.
- You do not need to run simulation tests in Godot, as it should follow the same logic that is in Python.
- You can take screenshots, test the game etc.
- Feel free to modify the main README.md to reflect the changes that are being committed.

## Current status
Hold'em version playable in the GUI (Dec 2026). Known issues to tune:
- Enemy damage is spiky: a flush or better can nearly one-shot the player (60 HP).
- Next ideas: tune numbers with a sim, cap enemy damage, enemy troops, deck-building.
