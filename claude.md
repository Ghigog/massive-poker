# Card game prototype

## What this is
A poker-hand incremental card game with a silly, Munchkin-style tone. Small team: Kai (rules, economy, Python prototype), Dylan (Godot build), Paolo (art). Rules are prototyped in Python and then ported to Godot, which is the game we actually play and test.

## Glossary
- **Run**: one game from hero choice to game over. A run is ~1 hour: a biome of 6 bosses, the 6th the **final boss**; then the next (harder) biome.
- **Hero**: Pietr or the Goblin King. You pick one at the start of a run; the other is the boss.
- **Boss / boss level**: the AI hero, back stronger each level (more HP and chips).
- **Mana** (was "points"): what you score from poker hands and spend on troops. Shown as a blue crystal.
- **Poker game** (also "hand" in the UI): one No-Limit Hold'em deal (4 betting rounds), then scoring, buying and a fight.
- **Fight**: the units' turns after each poker game. A unit's "round" inside a fight is one turn.
- **Deployment**: at each new boss both sides get the starting pool and play cards from their first hand before the first poker game.
- **Deck**: each side's 20+ cards (troops and effect cards), picked once per run from the hero's 30-card collection (not the poker deck).
- **Profile**: the player's saved progress (Godot `profile.gd`): unlocked heroes and stats (profile unlocks come later).

## Core loop (current design)
Exact numbers live in the code (see Files). This section is about mechanics.
- **Heroes.** You start a run by choosing Pietr or the Goblin King; the other hero is the boss. Each hero has a **collection** of 30 unique cards: its 7 troops, two variants of each, and the 9 effect cards (`effects.py`). The armies are balanced against each other; the boss's handicap is half its hand score (`rules.BOSS_MANA_RATE`) and a slightly smaller pool (`shop.enemy_starting_mana`).
- **Deployment.** Both sides get a starting pool, smaller at boss 1 and growing every boss (`rules.starting_pool`). You play cards from your first hand of 6, then **Deal hand** deals the first poker game (the button only shows during deployment). Unspent mana carries over. The AI buys its hero's opening army (the units it has), then fills up from its deck. The boss's new troops glow with a NEW tag until the next fight, and a "+3 Inebriated Goblin" line rises over its side (`main.show_summons`).
- **Poker.** Heads-up **No-Limit Texas Hold'em** with the standard rules (`poker.py` docstring), fresh 52-card deck each game, blinds 5/10. **4 betting rounds** (pre-flop, flop, turn, river; `poker.BETTING_ROUNDS`). The dealer posts the small blind and acts first pre-flop; the big blind acts first after the flop. Fold, check, call, bet (at least the big blind) or raise (at least the last bet or raise this round, `min_raise`), no cap on raises, all-in always allowed, uncalled chips go back. Bet buttons: min, half pot, pot, all-in, plus a slider for any amount ("Bet N" / "Raise to N"). The boss re-raises at most `ENEMY_RAISES` times per round (AI choice, not a rule). Chips are for betting and the shops. Pot goes to the best 7-card hand or whoever didn't fold.
- **Fold display.** When either side folds, a big red FOLD pops up next to its cards (`main.show_fold_stamp`) and the folded cards turn grey until the next deal. **Win display:** after the betting a banner over the table says who took the pot and with which hand (`main.show_winner`); the winner's best 5 cards get an outline in its colour (green you, red the boss). **Enemy bets:** a small / medium / large pile of chips next to the boss's cards shows its bet or raise this round (`chip_pile.gd`; min = small, half pot = medium, pot or all-in = large).
- **Enemy betting AI.** Bets by hand strength (discounts a scary table), calls by pot odds (its `EQUITY` is set a bit high so it doesn't fold too easily to big raises), bluffs sometimes. A hurt boss folds less when it has most of the chips and more when it's short (`poker.STUBBORN`).
- **Scoring.** After the betting you click 1-5 cards (yours + table). Balatro-style: only scoring cards count, (base + card values) x mult. High card is halved so it buys nothing. Folding = no score; the other side gets a small consolation and every troop of the folder takes `units.FOLD_DAMAGE` = 10 (B4: with less, folding while ahead was the best strategy; `bet_sim.py`). A guaranteed bit of mana every poker game ("forage", `rules.MANA_PER_HAND` = 10). Your best cards pulse gold.
- **Troop cap** (C1, `units.MAX_TROOPS` = 6, was 4): at most 6 troops per side on the field (the Protective Wall doesn't count). Playing a troop card when the field is full reinforces one of your troops instead (`units.reinforce`): it heals to full, or if unhurt gains `FORTIFY` = 25% max HP (a green "+N" badge). Costs the card's price. Dead troops are gone. The boss AI heals its hurt troops and fortifies at most once per poker game (`ai_buy(fortifies=1)`); the sim's player fortifies freely.
- **Deck** (D1, `deck.py`): once per run, after choosing your hero, the **deck screen** (`deck_screen.gd`) lets you pick at least `deck.DECK_MIN` = 20 of your 30 cards, no maximum (starts with `deck.default_deck`: all but Chips to Mana, Earthquake, Gale and the third variants). The boss uses `default_deck` of its own collection. Both decks are complete from boss 1 (no unlocks, no boss schedule) and start full again at every boss. **Hand** (D2): you hold up to `deck.HAND_SIZE` = 6 cards. At each new boss the deck is shuffled and you draw a hand for deployment; at the start of every poker game the hand refills to 6. Before a fight (deployment and the buy phase) you click cards to play them with mana: a troop card summons one troop (with a full field it heals or fortifies one), an effect card does its trick (D5/D6, below). A played card is gone for the rest of that boss fight. The boss plays from its own hand of 6 the same way (`units.ai_play`).
- **Unlocking cards:** removed for now (profile unlocks come later).
- **Fight.** Group attacks, sides taking turns (who starts alternates every fight). On your turn you pick a troop type (all its ready units attack together) and a target (`units.targets`: **any enemy unit in either row, or the enemy hero**, archers included; but while the enemy has a **Taunt** unit alive (the tanks: Turtle, Bear, Kondor and their variants, plus the Protective Wall; `units.taunters`), only those can be attacked. Rows still matter for the wheel). Units not needed to kill the target stay ready for a later turn (`units.group_attack`). Wheel / Kondor / Harpy groups need no target. Units still charging (cooldown) sit the fight out (`units.begin_fight`). Each troop shows when it attacks: READY (next fight) or "in N" (`units.fights_until_attack`), and the buy phase says how many on each side attack or charge next fight. The fight ends when every unit has acted. The AI (and the sim, and the Auto button) uses `units.ai_choice`: wheel first, then support, then the hardest-hitting group; targets: favourite, else priciest killable, else the enemy hero, else weakest; Bees sting the toughest unpoisoned unit. Every unit has a role (support, melee, ranged, tank) for the formation. **Formation** (`units.formation`, drawn by `battle_field.gd`): each row has bands from the middle outward (cheap melee, melee, tanks...), up to 2 units a column. Each unit shows its ATK and HP under it.
- **Effect cards** (D5/D6, `effects.py`), played from the hand before a fight, gone after: Hail (30 mana: 3 damage to every enemy troop), Storm (40: enemy ranged troops sit out the next fight, "grounded"), Gale (35: enemy troops lose 1 charge), Earthquake (30: 4 damage to every troop, both sides), Firestorm (20: 6 damage to the enemy hero), Health Potion (25: one of your troops to full HP; click the card, then the troop), Jungle Juice (40: your melee troops +`units.JUICE_BONUS` = 50% damage next fight, "!!" badge), Protective Wall (40: a 20 HP Taunt wall for the next fight, not counted in the 6 troops, one at a time; replaced the Shield wall stance), Chips to Mana (0: 10 chips become 5 mana). Damage numbers float up. The boss plays its effect cards after its troops with simple rules (`effects.ai_effect`: area damage when you have several troops, Storm vs ranged, Potion on a badly hurt troop, Juice with 2+ melee, Wall vs an army, Firestorm always, Chips to Mana when rich).
- **HP** (B2, interim): your hero `rules.PLAYER_HP` = 200, every boss of biome 1 `shop.BOSS_HP` = 150. With the 4-troop cap all unit attacks (and the Kondor's bite, and the Dwarf Shop attack upgrades) were multiplied by 6, and the Goblin King's troops got x1.3 attack and HP (B1/B2: the two heroes were uneven), for a boss fight of about 6 poker games (~5 minutes), Kai's target. The cap is now 6 and these numbers weren't retuned: retune after part B with the sim.
- **Win / lose.** Beat a boss: its HP hits 0 or it runs out of chips. Lose: your HP hits 0 or you run out of chips (this wins over killing the boss in the same fight). **Biomes** (`shop.BOSSES_PER_BIOME` = 6): the 6th boss is the final boss (`shop.FINAL_BOSS_HP` x HP, bigger loot); then the next biome (boss levels keep counting, `shop.BIOME_RAMP` more HP each biome; the map changes land and colours).
- **Between bosses.** Hero shop (hero upgrades) → world map. From boss 2 a Dwarf Shop (unit upgrades for your hero's troops) comes before each boss. The hero shop and Dwarf Shop show 3 random items per visit (`shop.offer`). All shops cost chips, on a shop backdrop (`shop_background.gd`) with a dwarf shopkeeper behind the counter who greets you with a random line each visit. Bosses drop 250 chips (final boss 750), boss chips grow +100 per boss (`shop.BOSS_CHIPS_GROWTH`), and every boss after the first gives you 500 chips when it appears (`shop.NEW_BOSS_CHIPS`).
- **Chips are the only shop currency** (essence was merged into chips): every upgrade shrinks your betting stack, and you must keep at least 1 chip. Bosses drop chips (`shop.BOSS_LOOT`); enemy units your units kill may drop a few (`units.LOOT_CHIPS`, chance per unit: `loot`). Fold penalties and hero retaliation never drop any.
- **Artefacts** (A1/A2, `artefacts.py`): found on the world map, kept for the run, each usable once per poker game. Only the Lens of Truth so far (shows the table cards still to come, during the betting): one branch of each biome's first fork holds it (`world_map` draws a glowing lens; skipped if you have it, `artefacts.find`). You start with none; Forward March! is gone. Shown in a row under the field; during a fight the **Pouch** button lists them (A2).
- **Look for Trouble** (`trouble.py`): pick 1 of 3 face-down cards of different ranks; if it's the highest (1 in 3): +150 mana, +200 chips, full HP. Otherwise your whole army runs away. Once every 4 poker games, while buying. **Hidden for now** (`main.TROUBLE_ENABLED = false`) until it is redesigned as a risky move.

## Units
- **Pietr:** Gnome (cheap melee), Elven Archer (ranged, back, x2 vs Kondor), Phoenix (melee, front or back, rebirth, x2 vs Skelly), Turtle (tank, shell blocks one wheel hit), Mini Battle Frog (cheap, cures its side's poison every `CURE_EVERY` = 3 turns, hero included, and still attacks), Piranha Plant (medium), Giant Mechanical Bear (expensive tank).
- **Goblin King:** Inebriated Goblin (cheap melee, may miss), Mr Skelly (ranged, back, wheel hits the whole front row), Bulbous Kondor (tank: throws Goblins at the hero, powers up the wheel into the back row, bites the priciest unit), Harpy (support, insults *every* Gnome/Archer: 2x damage taken for a while, then pecks one), Swarm of Bees (cheap, poison: every hit adds 1 poison to the unit or hero hit; a unit takes it at the start of each of its turns, a hero at the end of each fight; stings stack it up, and it wears off 3 ticks after the last sting (or when a Frog cures it); hero poison resets at a new boss). **Poison lasts `POISON_TURNS` = 3 ticks** after the last sting (same damage each tick), then wears off (`units.poison_tick`), Helicopter (medium, back), Headless Horseman (expensive).

- **Variants** (`units.PIETR_VARIANTS`, `GOBLIN_VARIANTS`, and the third ones `*_VARIANTS_3`): each troop has two more cards, the same troop in other colours (`hue`, drawn by `UnitArt.tint`) with slightly different stats: 21 troop cards per hero (the third variants mostly have more HP, less attack). A variant counts as its base troop for favourite targets, insults and AI wishes (`unit.family`), shares its shop upgrades and sound (`base_key`), and is a card in the collection like its base troop. The compendium shows variants on later spreads (tab at the bottom).

## Files
- `prototype/rules.py`: cards, hand scoring, showdown ranking, player HP, starting pool.
- `prototype/units.py`: unit stats, fighting, the heroes (`HEROES`) and the AI's buying.
- `prototype/deck.py`: decks: the collection (troops + effect cards), the default deck, drawing.
- `prototype/effects.py`: the effect cards: what they do (`play_effect`) and the AI's rules (`ai_effect`).
- `prototype/shop.py`: hero shop and Dwarf Shop items, boss HP/chips scaling, `upgraded()`.
- `prototype/poker.py`: one Hold'em game: blinds, bet sizes, pot, enemy betting AI.
- `prototype/artefacts.py`: artefact cards.
- `prototype/trouble.py`: Look for Trouble.
- `prototype/bet_sim.py`: betting sim (real poker, player betting strategies: is folding while ahead too strong?).
- `prototype/sim.py`: balance sim (no betting/chips/folds, best hands, both heroes, troop decks).
- Godot (root project, Godot 4.7): `scenes/main.tscn` + `scripts/*.gd`, one script per Python file (`deck.py` → `troop_deck.gd`, `trouble.py` → `trouble.gd`), plus Godot-only presentation and saving: `profile.gd` (profiles), `deck_screen.gd` (the deck builder: cards in Melee / Ranged / Tanks / Support / Effect sections, each troop next to its variants, border colour per type), `hand_card.gd` (a card in your hand: name, picture placeholder, ATK / HP / mana, short ability text), `effects.gd`, `menu_background.gd` (main menu backdrop), `shop_background.gd`, main menu and pause menu (Menu button / Esc) in `main.gd`; only the profile is saved, not a run in progress), `card_view.gd`, `sfx.gd` (sounds in `assets/sounds/`), `world_map.gd` (biomes), `compendium.gd`, `unit_art.gd` (unit drawings), `stat_badge.gd`, `chip_pile.gd` (the boss's bet pile), `battle_field.gd`. See `docs/godot_port.md`. `prototype/.gdignore` keeps Godot out of the Python folder.

## Commands
- Sim: from `prototype/`: `python sim.py [boss levels]` (no betting), `python sim.py tune`. Betting sim (B4): `python bet_sim.py [boss levels]` plays the real No-Limit betting with player strategies (caller, sensible, fold_ahead, always_fold).
- Godot editor/game: `D:\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe` (F5 runs the game).
- Godot smoke test (bot plays 4 runs, alternating heroes, up to boss 3 each; under 3 minutes): `sh scripts/tests/smoke.sh` (Git Bash; prints a summary, exits 1 on script errors or failed asserts). Raw command:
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
- Don't add Co-Authored-By or any Claude attribution lines to commit messages or PR descriptions.
- docs/design.md is the source of truth for the game's design. When a change alters how the game works, update it in the same commit and add a line to its decision log. Meeting notes and plan docs are history: don't update them.

## Current status (Dec 2026)
- Playable in Godot with hero choice, 20-card decks built once per run (branch `feature/meeting-changes`).
- Balance (Dec 2026, phase 5: decks of 20, hands of 5, effects, 4-troop cap, attacks x6, Goblin troops x1.3 attack and HP, HP 200 vs 150, forage 10; sim, AI picks both sides, no shop upgrades): Pietr / King win 97/95% (boss 1, 4-5 poker games), 96/85% (2), 87/78% (3, 5-6), 75/67% (4), 65/59% (5, ~7), 45/43% (6, final boss, ~8).
- Balance after playtest #4 (cap 6, hand 6, no retune): Pietr / King win 96/97% (boss 1, 3-4 poker games), 87/85% (3, 4-5), 51/53% (6, 6).
- Work step by step: no full sims after every change unless Kai asks.
- Next ideas: tricks for the newer troops (Frog, Piranha Plant, Bear, Bees, Helicopter, Horseman), the gamble pile, more artefacts. No 10th effect card for now.
