# Card game prototype

## What this is
A poker-hand incremental card game with a silly, Munchkin-style tone. Small team: Kai (rules, economy, Python prototype), Dylan (Godot build), Paolo (art). Rules are prototyped in Python and then ported to Godot, which is the game we actually play and test.

## Glossary
- **Run**: one game from hero choice to game over.
- **Hero**: Pietr or the Goblin King. You pick one at the start of a run; the other is the boss.
- **Boss / boss level**: the AI hero, back stronger each level (more HP and chips).
- **Poker game** (also "hand" in the UI): one Hold'em deal with 4 betting rounds, then scoring, buying and a fight.
- **Fight**: the units' turns after each poker game. A unit's "round" inside a fight is one turn.
- **Deployment**: before the first poker game of each boss, spend the starting pool.
- **Troop deck**: each hero's personal deck of unit cards (not the poker deck).

## Core loop (current design)
Exact numbers live in the code (see Files). This section is about mechanics.
- **Heroes.** You start a run by choosing Pietr or the Goblin King; the other hero is the boss. Boss 1 is Gnomes vs Goblins. More units join both decks at later bosses (`from_boss`): Archer/Skelly (boss 2), Phoenix/Kondor (3), Turtle/Harpy (4). The armies are balanced against each other; the boss's handicap is half its hand score (`rules.BOSS_POINT_RATE`) and a slightly smaller pool (`shop.enemy_starting_points`).
- **Deployment.** Both sides get a starting pool, smaller at boss 1 and growing every boss (`rules.starting_pool`). You buy any troop in your deck, as often as you like. The AI buys its hero's opening army (the units it has), then fills up from its deck.
- **Poker.** Heads-up Texas Hold'em, fresh 52-card deck each game, blinds 5/10, 4 betting rounds, max one bet + one raise per round. Bet buttons: min, half pot, pot, all-in. Chips are only for betting (and unlocking cards). Pot goes to the best 7-card hand or whoever didn't fold.
- **Enemy betting AI.** Bets by hand strength (discounts a scary table), calls by pot odds, bluffs sometimes. A hurt boss folds less when it has most of the chips and more when it's short (`poker.STUBBORN`).
- **Scoring.** After the betting you click 1-5 cards (yours + table). Balatro-style: only scoring cards count, (base + card values) x mult. High card is halved so it buys nothing. Folding = no score; the other side gets a small consolation. A guaranteed bit of points every poker game. Your best cards pulse gold.
- **Troop deck.** After the betting you pick up to 3 cards (`deck.PICKS`) of *different* units from your draw pile and buy them with points. Picked cards go to the discard pile (troops stay on the field); the rest stay in the deck, so the deck limits what you can buy. Empty draw pile = discard pile reshuffled. Each boss starts with a fresh deck: starting cards + cards of units that turn up at this boss + your unlocks. The boss does the same with its own deck.
- **Unlocking cards.** After each boss (after the hero shop) you can unlock new cards with **chips** (350 / 500 / 650: a winning player can afford about one after boss 1). Each unlock adds copies to your deck for the rest of the run. The boss gets the unlockable cards for free as levels go up (cheapest first). Unlockable cards have plain stats for now.
- **Fight.** Every unit has a role: support, melee, ranged or tank. Turn order (`units.turn_order`): on each side, units placed since the last fight first, then by role (support → melee → ranged → tank); sides alternate, and who strikes first alternates every fight. The game shows each unit's number in the coming order. Front units hit the front row, then the back row, then the hero; back units hit the back row first and never the hero. A unit's favourite target is hit first (any row) for x2; otherwise it hits the front of the formation, preferring units that already acted this fight. **Formation** (`units.formation`, drawn by `battle_field.gd`): each row has bands from the middle outward (cheap melee, melee, tanks...).
- **Win / lose.** Beat a boss: its HP hits 0 or it runs out of chips. Lose: your HP hits 0 or you run out of chips (this wins over killing the boss in the same fight).
- **Between bosses.** Hero shop (hero upgrades) → card unlock shop → world map. From boss 2 a Dwarf Shop (unit upgrades for your hero's troops) comes before each boss. All shops cost chips.
- **Chips are the only shop currency** (essence was merged into chips): every upgrade or unlock shrinks your betting stack, and you must keep at least 1 chip. Bosses drop chips (`shop.BOSS_LOOT`); enemy units your units kill may drop a few (`units.LOOT_CHIPS`, chance per unit: `loot`). Fold penalties and hero retaliation never drop any.
- **Artefacts.** Free cards in a row under the field. Forward March! (one-use, 1 per boss: back-row troop to the front). Lens of Truth (start of every run: reusable, shows the coming table cards, recharges).
- **"Look for Trouble" gamble pile:** only a placeholder in the layout. Planned comeback deck.

## Units
- **Pietr:** Gnome (cheap melee), Elven Archer (ranged, back, x2 vs Kondor), Phoenix (melee, front or back, rebirth, x2 vs Skelly), Turtle (tank, shell blocks one wheel hit). Unlockable: Mini Battle Frog (cheap), Piranha Plant (medium), Giant Mechanical Bear (expensive tank).
- **Goblin King:** Inebriated Goblin (cheap melee, may miss), Mr Skelly (ranged, back, wheel hits the whole front row), Bulbous Kondor (tank: throws Goblins at the hero, powers up the wheel into the back row, bites the priciest unit), Harpy (support, insults *every* Gnome/Archer: 2x damage taken for a while, then pecks one). Unlockable: Swarm of Bees (cheap), Helicopter (medium, back), Headless Horseman (expensive).

## Files
- `prototype/rules.py`: cards, hand scoring, showdown ranking, player HP, starting pool.
- `prototype/units.py`: unit stats, fighting, the heroes (`HEROES`) and the AI's buying.
- `prototype/deck.py`: troop decks: starting decks, drawing, unlocking cards.
- `prototype/shop.py`: hero shop and Dwarf Shop items, boss HP/chips scaling, `upgraded()`.
- `prototype/poker.py`: one Hold'em game: blinds, bet sizes, pot, enemy betting AI.
- `prototype/artefacts.py`: artefact cards.
- `prototype/sim.py`: balance sim (no betting/chips/folds, best hands, both heroes, troop decks).
- Godot (root project, Godot 4.7): `scenes/main.tscn` + `scripts/*.gd`, one script per Python file (`deck.py` → `troop_deck.gd`), plus Godot-only presentation: `card_view.gd`, `sfx.gd` (sounds in `assets/sounds/`), `world_map.gd`, `compendium.gd`, `unit_art.gd` (unit drawings), `stat_badge.gd`, `battle_field.gd`. See `docs/godot_port.md`. `prototype/.gdignore` keeps Godot out of the Python folder.

## Commands
- Sim: from `prototype/`: `python sim.py [boss levels]`, `python sim.py cards [levels]` (unlockable card stats), `python sim.py tune`.
- Godot editor/game: `D:\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe` (F5 runs the game).
- Godot smoke test (bot plays 4 runs, alternating heroes):
  `D:\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://scripts/tests/autoplay_test.gd`
  After adding a new `class_name` script, run once with `--headless --path . --import` first.

## Definition of done (for a rules change)
1. Python logic (`prototype/`), no print/input.
2. Sim updated if the change affects balance; run it and report the numbers.
3. Port to Godot (same names and numbers), plus any visuals (drawings, compendium text).
4. Godot smoke test passes.
5. Update this file, `README.md` and `docs/godot_port.md` if they mention the changed thing.

## How to work with me
- Feel free to write large chunks of code.
- Keep the code simple and readable: plain Python, small functions, no heavy libraries.
- Ask me questions instead of guessing design decisions.
- Python (`prototype/`) is for game logic only. Visuals, sound, animation, the map: Godot only. Logic changes: Python first, then port to Godot.
- I test in Godot (the old Tkinter GUI is gone).
- Keep responses short.
- No need to run sims in Godot: it follows the Python logic.
- You can take screenshots, run the game, etc.
- Work on a feature branch; update README.md to match what's being committed.

## Current status (Dec 2026)
- Playable in Godot with hero choice, troop decks and card unlocks (branch `feature/deckbuilding`).
- Balance (Dec 2026, sim, no betting, no unlocks/upgrades): both heroes win boss 1 100% in ~10-11 poker games; boss 2 ~90-95% (Pietr fights are long, ~23 games); boss 3 Pietr 97% / King 82%; boss 4 Pietr 83% / King 91% (after Turtle 1/45 -> 3/40); **boss 5 Pietr ~69% vs King ~96%: to fix.**
- Next ideas: tricks for the unlockable cards, the gamble pile, more artefacts.
