# Card game prototype

## What this is
A poker-hand incremental card game with a silly, Munchkin-style tone. Small team: Kai (rules, economy, Python prototype), Dylan (Godot build, later), Paolo (art). First goal is a simple playable Python prototype, later ported to Godot.

## Core loop (current design)
- Heads-up Texas Hold'em against the AI. Each poker game uses a fresh 52-card deck: 2 hole cards each (enemy's hidden), then flop (3), turn (1), river (1) on the table.
- 4 betting rounds per poker game (pre-flop, flop, turn, river). Fixed limit: blinds 5/10, bets 10 (pre-flop, flop) and 20 (turn, river), max one bet + one raise per round. You start with 800 chips (worst case loss is 120 per game, so at least 6 games); boss 1 has 800, +200 per later boss.
- Chips and points are separate. Chips are only for betting; the pot goes to the best 7-card poker hand (or to whoever didn't fold).
- After the betting, the player clicks 1-5 cards (own + table) to build a hand, then confirms to score points. Folding = no points that game; the other player gets a small consolation (10 points). Your best-scoring cards always have a pulsing gold border.
- Points, Balatro-style: only the scoring cards count. (base + card values) x mult. Face cards 10, ace 11, numbers face value. High card = one card, value halved (1-5 pts), so it can't buy anything; a pair is the minimum for a Gnome.
- Points are spent on troops. Unspent points carry over (no decay).
- The enemy (the Goblin King) also scores its best hand each game and buys units with the points.
- Fight: units take turns one at a time, alternating sides (your 1st, the King's 1st, your 2nd...). Who strikes first alternates every fight. Two rows: front units hit the front row, then the back row, then the hero; back units hit the back row first and never the hero. A unit's favourite target is hit first (any row) for x2.
- Beat a boss: enemy HP 0 or enemy out of chips. Then the shop, then the next boss (more HP, more chips, a scarier colour). Lose: your HP 0 or you're out of chips.
- Essence: rare shop currency (upgrades cost 1-5). Bosses drop 3. Enemy units killed by your units may drop 1 (Goblin 5%, Skelly 10%, Kondor 15%); fold penalties and hero retaliation never drop any.
- Numbers are placeholders. Boss 1 HP 90 came from a sim with alternating turns (median ~11-14 poker games, target 9-12).

## First prototype scope
- Silly, Munchkin-style units. Each has cost, attack, HP, cooldown and row.
- Player: Gnome (cheap front line, x2 vs Goblins), Elven Archer (back row, hard-hitting single target, faster than the Skelly's wheel, x2 vs Kondor), Phoenix (front or back, rebirth chance, x2 vs Skelly).
- Goblin King: Inebriated Goblin (super cheap front line, 10% miss), Mr Skelly with the Wheel (back row, low AoE on the whole front row), Bulbous Kondor (support tank; every 4 rounds it bites for 18 your priciest unit in any row, or you if you have no units). While a Kondor lives it throws one Goblin per turn at the player's face (the Goblin dies), and the Skelly's wheel rolls down its back over the front row into the back row for 3x damage.
- Troop cost is paid once, when bought.
- No map, no environments, no deck-building yet.

## Files
- `prototype/rules.py`: cards, hand scoring, showdown ranking. No print/input.
- `prototype/units.py`: unit stats, fighting, the Goblin King's shopping AI. No print/input.
- `prototype/shop.py`: essence upgrades between bosses, boss HP/chips scaling.
- `prototype/poker.py`: one Hold'em game: blinds, betting rounds, pot, simple enemy betting AI.
- `prototype/sim.py`: balance sim (no betting/chips, best hands, a few buying strategies). Run `python sim.py` from `prototype/`.
- `prototype/gui.py`: Tkinter window (HP bars, table, clickable cards, troops drawn on the field). Run `python prototype/gui.py`.
- Godot port (root Godot 4.7 project): `scenes/main.tscn` + `scripts/*.gd`, one script per Python file. See `docs/godot_port.md`. `prototype/.gdignore` keeps Godot out of the Python folder.

## How to work with me
- Feel free to write large chunks of code
- Keep the code simple and readable: plain Python, small functions, no heavy libraries.
- Ask me questions instead of guessing design decisions.
- Keep responses short.
- You can take screenshots, test the game etc.

## Current status
Hold'em version playable in the GUI (Dec 2026). Known issues to tune:
- Enemy damage is spiky: a flush or better can nearly one-shot the player (60 HP).
- Enemy AI is very basic (doesn't consider pot odds or the player's bets).
- Next ideas: tune numbers with a sim, cap enemy damage, enemy troops, deck-building.
